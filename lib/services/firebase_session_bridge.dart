import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import '../core/firebase_backend_config.dart';

/// Reuses the existing Supabase account ID as the Firebase UID. A trusted
/// Supabase Edge Function validates the Supabase session and mints the token.
abstract final class FirebaseSessionBridge {
  static Future<bool>? _pendingSync;
  static String? _pendingUid;
  static String? _pendingAal;
  static int _syncGeneration = 0;

  static Future<bool> syncCurrentSession() {
    if (!FirebaseBackendConfig.isConfigured || Firebase.apps.isEmpty) {
      return Future.value(false);
    }

    final client = Supabase.instance.client;
    final expectedUid = client.auth.currentSession?.user.id;
    final expectedAal = expectedUid == null
        ? null
        : client.auth.mfa.getAuthenticatorAssuranceLevel().currentLevel?.name;
    final pending = _pendingSync;
    if (pending != null &&
        _pendingUid == expectedUid &&
        _pendingAal == expectedAal) {
      return pending;
    }

    final previous = pending;
    final generation = ++_syncGeneration;
    _pendingUid = expectedUid;
    _pendingAal = expectedAal;
    final auth = FirebaseAuth.instance;
    final assurance = expectedUid == null
        ? null
        : client.auth.mfa.getAuthenticatorAssuranceLevel();
    final mfaRequired = assurance?.nextLevel?.name == 'aal2';
    final requiresMfa = mfaRequired && assurance?.currentLevel?.name != 'aal2';
    final firebaseUser = auth.currentUser;
    final clearPreviousFirebaseUser =
        firebaseUser != null &&
        (expectedUid == null || firebaseUser.uid != expectedUid || requiresMfa);
    final cleanup = clearPreviousFirebaseUser
        ? auth.signOut()
        : Future<void>.value();
    final operation = _syncCurrentSession(
      client: client,
      auth: auth,
      expectedUid: expectedUid,
      expectedAal: expectedAal,
      requiresMfa: requiresMfa,
      mfaRequired: mfaRequired,
      generation: generation,
      previous: previous,
      cleanup: cleanup,
    );
    _pendingSync = operation;
    return operation.whenComplete(() {
      if (_syncGeneration == generation && identical(_pendingSync, operation)) {
        _pendingSync = null;
        _pendingUid = null;
        _pendingAal = null;
      }
    });
  }

  static Future<bool> _syncCurrentSession({
    required SupabaseClient client,
    required FirebaseAuth auth,
    required String? expectedUid,
    required String? expectedAal,
    required bool requiresMfa,
    required bool mfaRequired,
    required int generation,
    required Future<bool>? previous,
    required Future<void> cleanup,
  }) async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // Continue cleanup and process the most recent authentication state.
      }
    }
    try {
      await cleanup;
    } catch (_) {
      // A later state check and sign-out attempt handle failed cleanup safely.
    }

    if (generation != _syncGeneration) return false;
    if (expectedUid == null) {
      if (auth.currentUser != null) await auth.signOut();
      return false;
    }
    if (!_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
      return false;
    }
    if (requiresMfa) {
      if (auth.currentUser?.uid == expectedUid) await auth.signOut();
      return false;
    }
    final currentFirebaseUser = auth.currentUser;
    if (currentFirebaseUser?.uid == expectedUid) {
      final claimsMatch = await _hasExpectedSecurityClaims(
        currentFirebaseUser!,
        expectedUid,
        expectedAal,
        mfaRequired,
      );
      if (!_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
        return false;
      }
      if (claimsMatch) return true;
      if (auth.currentUser?.uid == expectedUid) await auth.signOut();
    }

    final response = await client.functions.invoke('firebase-custom-token');
    if (!_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
      return false;
    }
    final data = response.data;
    final customToken = data is Map ? data['customToken']?.toString() : null;
    if (response.status < 200 ||
        response.status >= 300 ||
        customToken == null ||
        customToken.isEmpty) {
      throw StateError('Não foi possível abrir a sessão segura do Firebase.');
    }
    if (!_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
      return false;
    }

    final credential = await auth.signInWithCustomToken(customToken);
    if (credential.user?.uid != expectedUid ||
        !_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
      if (credential.user != null &&
          auth.currentUser?.uid == credential.user!.uid) {
        await auth.signOut();
      }
      if (!_sessionStillMatches(client, expectedUid, expectedAal, generation)) {
        return false;
      }
      throw StateError('A conta do Firebase não corresponde à conta EcoScan.');
    }
    return true;
  }

  static Future<bool> _hasExpectedSecurityClaims(
    User user,
    String expectedUid,
    String? expectedAal,
    bool mfaRequired,
  ) async {
    try {
      final token = await user.getIdTokenResult();
      final claims = token.claims;
      return claims?['supabase_claims_version'] == 1 &&
          claims?['supabase_uid'] == expectedUid &&
          claims?['supabase_aal'] == (expectedAal ?? 'aal1') &&
          claims?['supabase_mfa_required'] == mfaRequired;
    } catch (_) {
      return false;
    }
  }

  static bool _sessionStillMatches(
    SupabaseClient client,
    String expectedUid,
    String? expectedAal,
    int generation,
  ) {
    if (generation != _syncGeneration ||
        client.auth.currentSession?.user.id != expectedUid) {
      return false;
    }
    final currentAal = client.auth.mfa
        .getAuthenticatorAssuranceLevel()
        .currentLevel
        ?.name;
    return currentAal == expectedAal;
  }
}
