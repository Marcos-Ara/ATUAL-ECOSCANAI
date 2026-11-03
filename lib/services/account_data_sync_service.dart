import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/achievement_progress.dart';
import '../state/ecoscan_store.dart';
import 'correction_backup_sync_service.dart';
import 'scan_sync_service.dart';

/// Coordinates cloud restore, background sync, and the last save attempt.
/// Every mutation is written locally first; this service flushes pending data
/// when connectivity is available.
class AccountDataSyncService {
  AccountDataSyncService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static final AccountDataSyncService shared = AccountDataSyncService();

  final SupabaseClient _client;
  final Map<String, Future<bool>> _inFlight = <String, Future<bool>>{};
  final Map<String, int> _retryFailures = <String, int>{};
  final Map<String, DateTime> _retryAfter = <String, DateTime>{};

  Future<bool> restoreAccount(EcoScanStore store) async {
    final uid = _client.auth.currentUser?.id;
    final restored = await _runLocked(store, () => _restore(store));
    if (uid != null && restored) _clearRetryState(uid);
    return restored;
  }

  Future<bool> savePendingBeforeExit(EcoScanStore store) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return store.userId == 'guest-local' || store.userId == null;
    final saved = await _runLocked(store, () => _savePending(store, uid));
    if (saved) _clearRetryState(uid);
    return saved;
  }

  /// Retries the durable local outbox without downloading the full account
  /// history. Safe to call after reconnecting or on a foreground timer.
  Future<bool> syncPending(EcoScanStore store) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || store.userId != uid) return false;
    if (!store.hasPendingAccountSync) return true;
    final retryAfter = _retryAfter[uid];
    if (retryAfter != null && DateTime.now().isBefore(retryAfter)) return false;

    final saved = await _runLocked(store, () => _savePending(store, uid));
    if (saved) {
      _clearRetryState(uid);
      return true;
    }
    final failures = (_retryFailures[uid] ?? 0) + 1;
    _retryFailures[uid] = failures;
    final exponent = (failures - 1).clamp(0, 5).toInt();
    final seconds = (30 * (1 << exponent)).clamp(30, 900).toInt();
    _retryAfter[uid] = DateTime.now().add(Duration(seconds: seconds));
    return false;
  }

  void _clearRetryState(String uid) {
    _retryFailures.remove(uid);
    _retryAfter.remove(uid);
  }

  Future<bool> _runLocked(
    EcoScanStore store,
    Future<bool> Function() operation,
  ) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || store.userId != uid) return false;

    final existing = _inFlight[uid];
    if (existing != null) return existing;

    final result = Completer<bool>();
    final running = result.future;
    _inFlight[uid] = running;
    var success = false;
    try {
      success = await operation();
      return success;
    } catch (_) {
      return false;
    } finally {
      if (!result.isCompleted) result.complete(success);
      if (identical(_inFlight[uid], running)) _inFlight.remove(uid);
    }
  }

  Future<bool> _restore(EcoScanStore store) async {
    store.beginCloudRestore();
    try {
      return await _restoreFromSupabase(store);
    } finally {
      store.endCloudRestore();
    }
  }

  Future<bool> _restoreFromSupabase(EcoScanStore store) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || store.userId != uid) return false;
    final scanSync = ScanSyncService(client: _client);
    final correctionSync = CorrectionBackupSyncService(client: _client);

    // These account sections use separate tables. Fetch them together so a
    // slow profile or correction request does not hold up the scan history.
    final settingsFuture = _captureBool(
      () => store.syncAccountSettings().timeout(const Duration(seconds: 12)),
    );
    final deletionsFuture = _captureVoid(
      () => scanSync
          .reconcileDeletions(store)
          .timeout(const Duration(seconds: 20)),
    );
    final correctionsFuture = _captureBool(
      () => correctionSync
          .syncAndRestore(store)
          .timeout(const Duration(seconds: 35)),
    );
    final achievementsFuture = _captureIds(
      () => scanSync
          .fetchUnlockedAchievementIds()
          .timeout(const Duration(seconds: 15)),
    );

    final deletionsSaved = await deletionsFuture;
    if (!_isCurrent(store, uid)) return false;

    var scansSaved = false;
    var scansRestored = false;
    if (deletionsSaved) {
      // The local outbox can upload while the server pages are being read.
      // Each page is merged as soon as it arrives, so the newest history is
      // available before a large account finishes downloading.
      final scansSavedFuture = _captureBool(() async {
        await store.primePendingScanUploadQueue();
        return scanSync
            .syncPending(store)
            .timeout(const Duration(seconds: 35));
      });
      final scansRestoredFuture = _captureVoid(() async {
        await scanSync
            .fetchAll(
              onPage: (page) => store.mergeCloudDetections(page),
            )
            .timeout(const Duration(seconds: 35));
      });
      final scanResults = await Future.wait<bool>([
        scansSavedFuture,
        scansRestoredFuture,
      ]);
      scansSaved = scanResults[0];
      scansRestored = scanResults[1];
    }

    if (!_isCurrent(store, uid)) return false;
    final settingsSaved = await settingsFuture;
    final correctionsSaved = await correctionsFuture;
    final remoteUnlocked = await achievementsFuture;
    var success = deletionsSaved &&
        scansSaved &&
        scansRestored &&
        settingsSaved &&
        correctionsSaved &&
        remoteUnlocked != null;

    // If achievements cannot be read, keep the account usable and derive the
    // local set. The failed read remains eligible for a later retry.
    var unlocked = remoteUnlocked ?? <String>{};
    unlocked.addAll(
      AchievementProgress.build(
        scans: store.scanCount,
        categories: store.detections
            .map((record) => record.category)
            .toSet()
            .length,
        exploredMap: store.exploredMap,
        previouslyUnlocked: store.knownAchievementIds,
      ).where((item) => item.isUnlocked).map((item) => item.id),
    );
    if (!_isCurrent(store, uid)) return false;
    await store.rememberAchievementIds(unlocked);

    if (!_isCurrent(store, uid)) return false;
    await store.discardSyncedAccountCache();
    return success && _isCurrent(store, uid);
  }

  Future<bool> _captureBool(Future<bool> Function() operation) async {
    try {
      return await operation();
    } catch (_) {
      return false;
    }
  }

  Future<bool> _captureVoid(Future<void> Function() operation) async {
    try {
      await operation();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Set<String>?> _captureIds(
    Future<Set<String>> Function() operation,
  ) async {
    try {
      return await operation();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _savePending(EcoScanStore store, String uid) async {
    if (!_isCurrent(store, uid)) return false;
    try {
      await store.primePendingScanUploadQueue();
      await store.primePendingCorrectionUploadQueue();
    } catch (_) {
      return false;
    }
    if (!store.hasPendingAccountSync) {
      await store.discardSyncedAccountCache();
      return true;
    }

    final scanSync = ScanSyncService(client: _client);
    final correctionSync = CorrectionBackupSyncService(client: _client);

    final settingsFuture = _captureBool(
      () => store
          .syncPendingAccountSettings()
          .timeout(const Duration(seconds: 12)),
    );
    final correctionsFuture = _captureBool(
      () => correctionSync
          .uploadPending(store)
          .timeout(const Duration(seconds: 35)),
    );

    if (!_isCurrent(store, uid)) return false;
    var scansSaved = true;
    try {
      if (store.pendingScanDeletionIds.isNotEmpty) {
        await scanSync
            .reconcileDeletions(store)
            .timeout(const Duration(seconds: 20));
      }
    } catch (_) {
      scansSaved = false;
    }
    if (scansSaved && _isCurrent(store, uid)) {
      scansSaved = await _captureBool(() => scanSync
          .syncPending(store)
          .timeout(const Duration(seconds: 35)));
    }

    if (!_isCurrent(store, uid)) return false;
    final settingsSaved = await settingsFuture;
    final correctionsSaved = await correctionsFuture;
    final success = scansSaved && settingsSaved && correctionsSaved;
    if (!_isCurrent(store, uid)) return false;
    if (success && _isCurrent(store, uid)) {
      await store.discardSyncedAccountCache();
    }
    return success && _isCurrent(store, uid);
  }

  bool _isCurrent(EcoScanStore store, String uid) =>
      store.userId == uid && _client.auth.currentUser?.id == uid;
}
