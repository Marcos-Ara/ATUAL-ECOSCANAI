import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/backend_config.dart';
import '../core/donation_access_policy.dart';
import '../legal/legal_document_versions.dart';
import 'firebase_account_backup_service.dart';
import 'firebase_session_bridge.dart';

class Account {
  const Account({
    required this.uid,
    required this.email,
    required this.name,
    required this.verified,
  });

  final String uid;
  final String email;
  final String name;
  final bool verified;

  factory Account.fromSupabase(User user, {String? profileName}) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final email = user.email ?? '';
    final provider = user.appMetadata['provider']?.toString();

    final savedName = profileName?.trim() ?? '';
    final fullName = metadata['full_name']?.toString().trim() ?? '';
    final providerName = metadata['name']?.toString().trim() ?? '';
    final metadataName = fullName.isNotEmpty ? fullName : providerName;
    final name = savedName.isNotEmpty
        ? savedName
        : metadataName.isNotEmpty
        ? metadataName
        : (email.contains('@') ? email.split('@').first : '');

    return Account(
      uid: user.id,
      email: email,
      name: name,
      // Supabase confirms identities authenticated by an external provider
      // such as Google. Requiring emailConfirmedAt alone can strand a valid
      // OAuth user on the e-mail verification screen.
      verified:
          user.emailConfirmedAt != null ||
          (provider != null && provider.isNotEmpty && provider != 'email'),
    );
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, [this.details]);

  final String code;
  final String? details;

  @override
  String toString() => switch (code) {
    'INVALID_CREDENTIALS' =>
      'E-mail ou senha incorretos. Se sua conta foi criada com Google, entre com Google e defina uma senha no Perfil para usar os dois métodos na mesma conta.',
    'EMAIL_EXISTS' =>
      'Este e-mail já possui uma conta. Entre com Google; depois, no Perfil, você pode definir uma senha para usar os dois métodos na mesma conta.',
    'INVALID_EMAIL' => 'Digite um e-mail válido.',
    'WEAK_PASSWORD' => 'Use uma senha com pelo menos 6 caracteres.',
    'TOO_MANY_REQUESTS' => 'Muitas tentativas. Aguarde e tente novamente.',
    'EMAIL_NOT_CONFIRMED' => 'Confirme seu e-mail antes de entrar.',
    'LEGAL_ACCEPTANCE_REQUIRED' =>
      'Leia a Política de Privacidade e aceite os Termos de Uso para continuar.',
    'LOCAL_LEGAL_ACCEPTANCE_SAVE' =>
      'Não foi possível salvar sua confirmação neste dispositivo. Libere espaço e tente novamente.',
    'EMAIL_DELIVERY_NOT_CONFIGURED' =>
      'O Supabase não conseguiu enviar o e-mail. Configure um SMTP para enviar mensagens a esse endereço.',
    'EMAIL_IN_USE' => 'Esse e-mail já está vinculado a outra conta.',
    'REAUTHENTICATION_NEEDED' =>
      'Peça um novo código de verificação por e-mail e tente novamente.',
    'REAUTHENTICATION_INVALID' =>
      'O código de verificação está incorreto ou expirou. Peça outro código.',
    'SESSION_EXPIRED' => 'Sua sessão expirou. Entre novamente.',
    'PROFILE_SAVE' =>
      'Não foi possível salvar o nome no perfil da conta. Tente novamente.',
    'PROFILE_NAME_REQUIRED' => 'Digite o nome que deseja usar no perfil.',
    'NETWORK' =>
      'Sem conexão com o serviço. Confira a internet e tente novamente.',
    'GOOGLE_CONFIG' =>
      'O login com Google ainda precisa ser habilitado e configurado no Supabase.',
    'GOOGLE_EXCHANGE' =>
      'O Google respondeu, mas o Supabase não conseguiu concluir o login. Confira o Client ID e o Client Secret do Google no Supabase e tente novamente.',
    'GOOGLE_TIMEOUT' =>
      'O Google não concluiu o retorno ao EcoScan. Confira a URL de retorno do app nas configurações do Supabase e tente novamente.',
    'CANCELED' => 'Acesso cancelado.',
    _ =>
      details?.isNotEmpty == true
          ? 'Não foi possível concluir: $details'
          : 'Não foi possível concluir. Tente novamente.',
  };
}

class AuthSession extends ChangeNotifier {
  static const guestUserId = 'guest-local';
  static const _pendingGoogleLegalAcceptanceKey =
      'ecoscan.legal.pending_google_acceptance.v1';
  static const _pendingLegalAcceptanceKeyPrefix =
      'ecoscan.legal.pending_acceptance.v1.';

  // ============================================================
  // REDIRECT DO APP MOBILE
  // ============================================================
  //
  // Depois de:
  // - confirmar o e-mail
  // - entrar com Google
  // - redefinir a senha
  // - alterar o e-mail
  //
  // o Supabase deve voltar para o EcoScan.
  //
  static const String _mobileAuthRedirect = BackendConfig.mobileAuthRedirect;

  AuthSession({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client {
    // Supabase Flutter already restores the locally persisted session during
    // initialization. Start from that value instead of running a second restore
    // pass from the UI, which caused duplicate auth-state rebuilds.
    _applyUser(_client.auth.currentUser);
    unawaited(_restoreLocalLegalAcceptance());
    unawaited(refreshProfileName());
    unawaited(_syncFirebaseSession());

    _authSubscription = _client.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.passwordRecovery) {
          passwordRecovery = true;
        } else if (data.event == AuthChangeEvent.signedOut) {
          passwordRecovery = false;
        }

        _applyUser(data.session?.user ?? _client.auth.currentUser);
        if (data.event == AuthChangeEvent.signedIn ||
            data.event == AuthChangeEvent.initialSession) {
          unawaited(refreshProfileName());
          unawaited(_restoreLocalLegalAcceptance());
        }
        unawaited(_syncFirebaseSession());

        if (data.event == AuthChangeEvent.signedIn) {
          authNotice = null;
          unawaited(_recordPendingGoogleLegalAcceptance());
        }

        // A completed auth event means any pending Google launch is over.
        if (data.event == AuthChangeEvent.signedIn ||
            data.event == AuthChangeEvent.initialSession ||
            data.event == AuthChangeEvent.signedOut) {
          _clearGoogleGuard(notify: false);
        }

        notifyListeners();
      },
      onError: (Object error, StackTrace _) {
        // OAuth callback errors must never lock the whole application on an
        // error screen. Keep the user on the login page and show an actionable
        // message instead. A new Google attempt will replace the failed callback
        // URL in the browser.
        final failure = _failureFor(error);

        authNotice = failure.toString();

        _clearGoogleGuard(notify: false);

        notifyListeners();
      },
    );
  }

  final SupabaseClient _client;
  final Map<String, String> _profileNameCache = <String, String>{};
  final Map<String, Future<void>> _profileNameReads = <String, Future<void>>{};
  final Map<String, int> _profileNameVersions = <String, int>{};
  final Set<String> _locallyAcceptedLegalUsers = <String>{};
  Future<bool>? _legalAcceptanceSync;
  String? _pendingEmailChange;

  String? get pendingEmailChange => _pendingEmailChange;

  /// Loads the canonical display name asynchronously so the app can open
  /// immediately and then prefer the user's saved Supabase profile over OAuth
  /// provider metadata.
  Future<void> refreshProfileName() {
    final user = _client.auth.currentUser;
    if (user == null) return Future<void>.value();
    final pending = _profileNameReads[user.id];
    if (pending != null) return pending;
    final operation = _loadProfileName(user);
    _profileNameReads[user.id] = operation;
    return operation.whenComplete(() {
      if (identical(_profileNameReads[user.id], operation)) {
        _profileNameReads.remove(user.id);
      }
    });
  }

  Future<void> _loadProfileName(User user) async {
    final versionAtStart = _profileNameVersions[user.id] ?? 0;
    try {
      final row = await _client
          .from('perfis')
          .select('nome_completo')
          .eq('usuario_id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      final currentUser = _client.auth.currentUser;
      if (currentUser == null || currentUser.id != user.id) return;
      if ((_profileNameVersions[user.id] ?? 0) != versionAtStart) return;
      final savedName = row?['nome_completo']?.toString().trim() ?? '';
      if (savedName.isEmpty) {
        _profileNameCache.remove(user.id);
      } else {
        _profileNameCache[user.id] = savedName;
      }
      account = Account.fromSupabase(currentUser, profileName: savedName);
      notifyListeners();
    } catch (_) {
      // A profile-read failure must not block login or replace provider data.
    }
  }

  Future<void> _syncFirebaseSession() async {
    try {
      await FirebaseSessionBridge.syncCurrentSession();
    } catch (_) {
      // Keep the existing Supabase login usable if Firebase is not configured
      // or temporarily unavailable. The account outbox retries cloud writes.
    }
  }

  late final StreamSubscription<AuthState> _authSubscription;

  Timer? _googleGuardTimer;

  Account? account;

  String? authNotice;

  bool googleBusy = false;
  bool _signOutInProgress = false;

  bool get signOutInProgress => _signOutInProgress;

  bool passwordRecovery = false;

  bool guestMode = false;

  String? _pendingVerificationEmail;

  bool get isGuest => guestMode && account == null;

  User? get currentSupabaseUser => _client.auth.currentUser;

  bool get hasGoogleIdentity {
    final user = _client.auth.currentUser;
    if (account == null || isGuest || user == null) return false;
    return DonationAccessPolicy.hasGoogleIdentity(
      appMetadata: user.appMetadata,
      identityProviders:
          user.identities?.map((identity) => identity.provider) ??
          const <String>[],
    );
  }

  String? get verificationEmail {
    final email = account?.email;
    return email != null && email.isNotEmpty
        ? email
        : _pendingVerificationEmail;
  }

  bool get googleReady =>
      BackendConfig.supabaseUrl.isNotEmpty &&
      BackendConfig.supabasePublicKey.isNotEmpty;

  /// A Google-only account can add a password without creating another user.
  /// Keeping both sign-in methods on this Supabase user preserves its UID and
  /// therefore restores the same scans, corrections and preferences.
  bool get hasEmailPassword {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    return user.identities?.any((identity) => identity.provider == 'email') ==
            true ||
        user.appMetadata['provider'] == 'email';
  }

  bool get needsLegalAcceptance {
    if (account == null || isGuest) return false;
    if (_locallyAcceptedLegalUsers.contains(account!.uid)) return false;
    final metadata =
        _client.auth.currentUser?.userMetadata ?? const <String, dynamic>{};
    return metadata['legal_terms_version'] != LegalDocumentVersions.terms ||
        metadata['legal_privacy_version'] != LegalDocumentVersions.privacy;
  }

  Map<String, dynamic> _legalAcceptanceMetadata() => {
    'legal_terms_version': LegalDocumentVersions.terms,
    'legal_privacy_version': LegalDocumentVersions.privacy,
  };

  String get _legalAcceptanceFingerprint =>
      '${LegalDocumentVersions.terms}|${LegalDocumentVersions.privacy}';

  String _pendingLegalAcceptanceKey(String userId) =>
      '$_pendingLegalAcceptanceKeyPrefix$userId';

  Future<void> _saveLocalLegalAcceptance(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _pendingLegalAcceptanceKey(userId),
      _legalAcceptanceFingerprint,
    );
    if (!saved) throw const AuthFailure('LOCAL_LEGAL_ACCEPTANCE_SAVE');
    _locallyAcceptedLegalUsers.add(userId);
  }

  Future<void> _restoreLocalLegalAcceptance() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_client.auth.currentUser?.id != user.id) return;
      final key = _pendingLegalAcceptanceKey(user.id);
      final saved = preferences.getString(key);
      if (saved != _legalAcceptanceFingerprint) {
        if (saved != null) await preferences.remove(key);
        return;
      }
      if (_locallyAcceptedLegalUsers.add(user.id)) notifyListeners();
      unawaited(syncPendingLegalAcceptance());
    } catch (_) {
      // The account remains usable; a new legal confirmation can be saved later.
    }
  }

  /// Stores the user's choice first, so accepting updated documents does not
  /// require an internet connection. Cloud metadata is retried in background.
  Future<bool> acceptLegalDocuments() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthFailure('AUTH', 'Entre na sua conta para continuar.');
    }
    await _saveLocalLegalAcceptance(user.id);
    final sync = syncPendingLegalAcceptance();
    final synced = await sync.timeout(
      const Duration(seconds: 2),
      onTimeout: () => false,
    );
    notifyListeners();
    return synced;
  }

  /// Retries legal acceptance metadata without blocking local app access.
  Future<bool> syncPendingLegalAcceptance() {
    final running = _legalAcceptanceSync;
    if (running != null) return running;
    final operation = _syncPendingLegalAcceptance();
    _legalAcceptanceSync = operation;
    return operation.whenComplete(() {
      if (identical(_legalAcceptanceSync, operation)) {
        _legalAcceptanceSync = null;
      }
    });
  }

  Future<bool> _syncPendingLegalAcceptance() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final key = _pendingLegalAcceptanceKey(user.id);
      final saved = preferences.getString(key);
      if (saved == null) return true;
      if (saved != _legalAcceptanceFingerprint) {
        _locallyAcceptedLegalUsers.remove(user.id);
        await preferences.remove(key);
        notifyListeners();
        return false;
      }
      _locallyAcceptedLegalUsers.add(user.id);
      final metadata = user.userMetadata ?? const <String, dynamic>{};
      if (metadata['legal_terms_version'] == LegalDocumentVersions.terms &&
          metadata['legal_privacy_version'] == LegalDocumentVersions.privacy) {
        await preferences.remove(key);
        return true;
      }
      final response = await _client.auth
          .updateUser(UserAttributes(data: _legalAcceptanceMetadata()))
          .timeout(const Duration(seconds: 5));
      if (_client.auth.currentUser?.id != user.id) return false;
      _applyUser(response.user ?? _client.auth.currentUser);
      await preferences.remove(key);
      notifyListeners();
      return true;
    } catch (_) {
      // Keep the accepted versions locally and retry when internet returns.
      return false;
    }
  }

  Future<void> _recordPendingGoogleLegalAcceptance() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(_pendingGoogleLegalAcceptanceKey) != true) {
        return;
      }
      final user = _client.auth.currentUser;
      if (user == null) return;
      await _saveLocalLegalAcceptance(user.id);
      await preferences.remove(_pendingGoogleLegalAcceptanceKey);
      notifyListeners();
      unawaited(syncPendingLegalAcceptance());
    } catch (_) {
      authNotice =
          'Não foi possível salvar o aceite neste dispositivo. Tente novamente.';
      notifyListeners();
    }
  }

  /// A verified second factor requires a one-time code before opening the app.
  /// Supabase Auth keeps the AAL state in the signed session token.
  bool get requiresMfaChallenge {
    if (account == null || isGuest || _client.auth.currentSession == null) {
      return false;
    }
    final assurance = _client.auth.mfa.getAuthenticatorAssuranceLevel();
    return assurance.nextLevel?.name == 'aal2' &&
        assurance.currentLevel?.name != 'aal2';
  }

  Future<List<Factor>> listVerifiedTotpFactors() async {
    try {
      return (await _client.auth.mfa.listFactors()).totp;
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<AuthMFAEnrollResponse> beginTotpEnrollment() async {
    try {
      return await _client.auth.mfa.enroll(
        factorType: FactorType.totp,
        issuer: 'EcoScan AI',
        friendlyName: 'EcoScan AI',
      );
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<void> verifyTotpEnrollment({
    required String factorId,
    required String code,
  }) async {
    try {
      await _client.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: code.trim(),
      );
      _applyUser(_client.auth.currentUser);
      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<void> verifyTotpSignIn({
    required String factorId,
    required String code,
  }) async {
    try {
      await _client.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: code.trim(),
      );
      _applyUser(_client.auth.currentUser);
      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<void> removeTotpFactor(String factorId) async {
    try {
      await _client.auth.mfa.unenroll(factorId);
      final response = await _client.auth.getUser();
      _applyUser(response.user);
      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<void> discardTotpEnrollment(String factorId) async {
    try {
      await _client.auth.mfa.unenroll(factorId);
    } catch (error) {
      // An unfinished factor is not active; ignore cleanup errors when the
      // enrollment has already expired or the user cancelled the session.
      if (_client.auth.currentSession == null) return;
      throw _failureFor(error);
    }
  }

  // ============================================================
  // URL DE RETORNO
  // ============================================================

  String get _redirectUrl {
    if (kIsWeb) {
      return Uri.base.origin;
    }

    return _mobileAuthRedirect;
  }

  void _applyUser(User? user) {
    if (user == null) {
      account = null;
      return;
    }

    // A real Supabase session always wins over the local visitor session.
    guestMode = false;

    if (_pendingEmailChange != null &&
        (user.email ?? '').toLowerCase() ==
            _pendingEmailChange!.toLowerCase()) {
      _pendingEmailChange = null;
    }
    account = Account.fromSupabase(
      user,
      profileName: _profileNameCache[user.id],
    );
    if (account!.verified) {
      _pendingVerificationEmail = null;
    }
  }

  void continueAsGuest() {
    _clearGoogleGuard(notify: false);

    authNotice = null;

    passwordRecovery = false;

    account = null;

    _pendingVerificationEmail = null;

    guestMode = true;

    notifyListeners();
  }

  void leaveGuest() {
    if (!guestMode) return;

    guestMode = false;

    authNotice = null;

    notifyListeners();
  }

  AuthFailure _failureFor(Object error) {
    if (error is AuthFailure) return error;

    if (error is AuthException) {
      final message = error.message.toLowerCase();

      if (message.contains('invalid login credentials') ||
          message.contains('invalid credentials')) {
        return const AuthFailure('INVALID_CREDENTIALS');
      }

      if (message.contains('email not confirmed')) {
        return const AuthFailure('EMAIL_NOT_CONFIRMED');
      }

      if (message.contains('already registered') ||
          message.contains('already been registered')) {
        return const AuthFailure('EMAIL_EXISTS');
      }

      if (message.contains('email already in use') ||
          message.contains('email address is already') ||
          message.contains('email_exists')) {
        return const AuthFailure('EMAIL_IN_USE');
      }

      if (message.contains('valid email') ||
          message.contains('invalid email')) {
        return const AuthFailure('INVALID_EMAIL');
      }

      if (message.contains('password') &&
          (message.contains('6') || message.contains('weak'))) {
        return const AuthFailure('WEAK_PASSWORD');
      }

      if (message.contains('rate limit') ||
          message.contains('too many') ||
          message.contains('over_email_send_rate_limit')) {
        return const AuthFailure('TOO_MANY_REQUESTS');
      }

      if (message.contains('smtp') ||
          message.contains('email address not authorized') ||
          message.contains('email_address_not_authorized') ||
          message.contains('error sending confirmation') ||
          message.contains('failed to send') ||
          message.contains('mail provider')) {
        return const AuthFailure('EMAIL_DELIVERY_NOT_CONFIGURED');
      }

      if (message.contains('unable to exchange external code') ||
          message.contains('unexpected_failure') ||
          message.contains('oauth callback')) {
        return const AuthFailure('GOOGLE_EXCHANGE');
      }

      if (message.contains('session') || message.contains('jwt')) {
        return const AuthFailure('SESSION_EXPIRED');
      }
      if (message.contains('reauthentication_needed')) {
        return const AuthFailure('REAUTHENTICATION_NEEDED');
      }
      if (message.contains('reauthentication_not_valid') ||
          message.contains('invalid reauthentication')) {
        return const AuthFailure('REAUTHENTICATION_INVALID');
      }

      return AuthFailure('AUTH', error.message);
    }

    final text = error.toString().toLowerCase();

    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('failed host lookup')) {
      return const AuthFailure('NETWORK');
    }

    return AuthFailure('UNKNOWN', error.toString());
  }

  Future<void> reload() async {
    // Cadastro com confirmação de e-mail normalmente não cria uma sessão até
    // o usuário abrir o link. Nesse estado, consultar getUser() gera
    // "session missing" e acabava mostrando "sessão expirada" na tela de
    // verificação. Apenas aguardamos o deep link do Supabase.
    if (_client.auth.currentSession == null &&
        (verificationEmail?.isNotEmpty == true || account?.verified == false)) {
      notifyListeners();
      return;
    }

    try {
      final response = await _client.auth.getUser();

      _applyUser(response.user);

      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // LOGIN E-MAIL / SENHA
  // ============================================================

  Future<void> signIn(String email, String password) async {
    guestMode = false;

    authNotice = null;

    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      _applyUser(response.user);

      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // CADASTRO
  // ============================================================

  Future<void> register(
    String name,
    String email,
    String password, {
    required bool termsAccepted,
    required bool privacyAcknowledged,
  }) async {
    if (!termsAccepted || !privacyAcknowledged) {
      throw const AuthFailure('LEGAL_ACCEPTANCE_REQUIRED');
    }
    guestMode = false;

    authNotice = null;

    final normalizedEmail = email.trim();

    try {
      final response = await _client.auth.signUp(
        email: normalizedEmail,
        password: password,
        emailRedirectTo: _redirectUrl,
        data: {'full_name': name.trim(), ..._legalAcceptanceMetadata()},
      );

      final user = response.user;

      // Com "Confirm email" ativo, o Supabase evita revelar contas existentes
      // por erro HTTP. Para um e-mail já cadastrado, a resposta de signUp pode
      // vir sem sessão e com a lista de identities vazia. Não devemos tratar
      // isso como novo cadastro nem abrir a tela "Verifique seu e-mail".
      if (response.session == null &&
          user != null &&
          user.identities?.isEmpty == true) {
        account = null;
        _pendingVerificationEmail = null;
        notifyListeners();
        throw const AuthFailure('EMAIL_EXISTS');
      }

      if (user == null) {
        throw const AuthFailure(
          'AUTH',
          'Não foi possível criar a conta. Tente novamente.',
        );
      }

      _pendingVerificationEmail = normalizedEmail;
      _applyUser(user);

      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // REENVIAR E-MAIL DE CONFIRMAÇÃO
  // ============================================================

  Future<void> sendVerification() async {
    final email = verificationEmail;

    if (email == null || email.isEmpty) {
      throw const AuthFailure('SESSION_EXPIRED');
    }

    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email,

        // O e-mail reenviado também volta para o EcoScan.
        emailRedirectTo: _redirectUrl,
      );
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // RECUPERAÇÃO DE SENHA
  // ============================================================

  Future<void> resetPassword(String email) async {
    authNotice = null;

    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: _redirectUrl,
      );
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // ATUALIZAR PERFIL
  // ============================================================

  Future<void> updateProfileName(String name) async {
    final cleanedName = name.trim();
    if (cleanedName.isEmpty) {
      throw const AuthFailure('PROFILE_NAME_REQUIRED');
    }
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthFailure('SESSION_EXPIRED');

    try {
      final rows = await _client
          .from('perfis')
          .update(<String, dynamic>{
            'nome_completo': cleanedName,
            'atualizado_em': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('usuario_id', user.id)
          .select('usuario_id');
      if (rows.isEmpty) throw const AuthFailure('PROFILE_SAVE');

      _profileNameVersions[user.id] = (_profileNameVersions[user.id] ?? 0) + 1;
      _profileNameCache[user.id] = cleanedName;
      account = Account.fromSupabase(user, profileName: cleanedName);
      notifyListeners();

      // Firebase stores only the most recent action. A delayed/offline Firebase
      // write must not block the already-confirmed Supabase profile update.
      unawaited(() async {
        try {
          await FirebaseAccountBackupService.shared.saveProfile(
            user.id,
            displayName: cleanedName,
            email: user.email ?? '',
          );
        } catch (_) {}
      }());
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure('PROFILE_SAVE', error.toString());
    }
  }

  /// Starts a verified email-change request. The current email stays active
  /// until Supabase confirms the address and updates the authenticated user.
  Future<bool> requestEmailChange(String email) async {
    final cleanedEmail = email.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanedEmail)) {
      throw const AuthFailure('INVALID_EMAIL');
    }
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthFailure('SESSION_EXPIRED');
    final currentEmail = user.email?.trim() ?? '';
    if (cleanedEmail.toLowerCase() == currentEmail.toLowerCase()) return false;

    try {
      final response = await _client.auth.updateUser(
        UserAttributes(email: cleanedEmail),
        emailRedirectTo: _redirectUrl,
      );
      _applyUser(response.user ?? user);
      if ((account?.email ?? '').toLowerCase() != cleanedEmail.toLowerCase()) {
        _pendingEmailChange = cleanedEmail;
      }
      notifyListeners();
      unawaited(() async {
        try {
          await FirebaseAccountBackupService.shared.recordLatestAction(
            user.id,
            type: 'email_change_requested',
            resourceId: 'profile-email',
            occurredAt: DateTime.now().toUtc(),
            details: <String, dynamic>{'confirmationRequired': true},
          );
        } catch (_) {}
      }());
      return true;
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // ALTERAR SENHA
  // ============================================================

  Future<void> requestPasswordChangeVerification() async {
    try {
      if (_client.auth.currentUser == null) {
        throw const AuthFailure('SESSION_EXPIRED');
      }
      await _client.auth.reauthenticate();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  Future<void> changePassword(
    String current,
    String next, {
    required String emailVerificationCode,
  }) async {
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(
          password: next,
          currentPassword: current,
          nonce: emailVerificationCode.trim(),
        ),
      );

      _applyUser(response.user);

      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  /// Adds the email/password sign-in method to an authenticated provider
  /// account. This keeps Google and password sign-in on the same Supabase UID.
  Future<void> setInitialPassword(
    String next, {
    required String emailVerificationCode,
  }) async {
    if (next.length < 6) throw const AuthFailure('WEAK_PASSWORD');
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthFailure('SESSION_EXPIRED');
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(password: next, nonce: emailVerificationCode.trim()),
      );
      _applyUser(response.user ?? user);
      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  // ============================================================
  // FINALIZAR RECUPERAÇÃO DE SENHA
  // ============================================================

  Future<void> completePasswordRecovery(String next) async {
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(password: next),
      );

      _applyUser(response.user);

      passwordRecovery = false;

      notifyListeners();
    } catch (error) {
      throw _failureFor(error);
    }
  }

  void _clearGoogleGuard({bool notify = true}) {
    _googleGuardTimer?.cancel();

    _googleGuardTimer = null;

    if (!googleBusy) return;

    googleBusy = false;

    if (notify) {
      notifyListeners();
    }
  }

  void clearAuthNotice() {
    if (authNotice == null) return;

    authNotice = null;

    notifyListeners();
  }

  // ============================================================
  // LOGIN GOOGLE
  // ============================================================

  Future<void> signInGoogle({required bool legalDocumentsAccepted}) async {
    if (!legalDocumentsAccepted) {
      throw const AuthFailure('LEGAL_ACCEPTANCE_REQUIRED');
    }
    guestMode = false;

    // Prevent two OAuth requests from being launched by a double click or a
    // rebuild while the browser is opening. There is only one Google auth path.
    if (googleBusy) return;

    if (!googleReady) {
      throw const AuthFailure('GOOGLE_CONFIG');
    }

    if (_client.auth.currentSession != null) {
      return;
    }

    authNotice = null;

    googleBusy = true;

    notifyListeners();

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_pendingGoogleLegalAcceptanceKey, true);
      final started = await _client.auth.signInWithOAuth(
        OAuthProvider.google,

        // WEB:
        // retorna para o domínio do site.
        //
        // ANDROID:
        // retorna para ecoscan://login-callback/
        redirectTo: _redirectUrl,

        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,

        queryParams: const {'prompt': 'select_account'},
      );

      if (!started) {
        await preferences.remove(_pendingGoogleLegalAcceptanceKey);
        throw const AuthFailure('CANCELED');
      }

      // On web the page normally redirects immediately. On mobile, if the
      // external auth screen is cancelled, allow a new attempt after a while.
      _googleGuardTimer?.cancel();

      _googleGuardTimer = Timer(const Duration(seconds: 60), () {
        if (account == null && _client.auth.currentSession == null) {
          authNotice = const AuthFailure('GOOGLE_TIMEOUT').toString();
          _clearGoogleGuard();
        }
      });
    } catch (error) {
      _clearGoogleGuard();

      throw _failureFor(error);
    }
  }

  // ============================================================
  // SAIR
  // ============================================================

  Future<void> signOut() async {
    if (_signOutInProgress) return;
    _signOutInProgress = true;
    notifyListeners();
    _clearGoogleGuard(notify: false);

    authNotice = null;

    if (guestMode) {
      guestMode = false;

      account = null;
      _pendingEmailChange = null;
      _signOutInProgress = false;

      notifyListeners();

      return;
    }

    try {
      await _client.auth.signOut();
    } catch (error) {
      try {
        await _client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // Keep clearing local session state even if the SDK cannot persist it.
      }
      throw _failureFor(error);
    } finally {
      try {
        await FirebaseSessionBridge.syncCurrentSession();
      } catch (_) {}
      account = null;
      _pendingVerificationEmail = null;
      _pendingEmailChange = null;
      _signOutInProgress = false;

      notifyListeners();
    }
  }

  /// Clears local auth providers after the server has deleted the account.
  Future<void> clearLocalSessionAfterAccountDeletion() =>
      clearLocalAuthSession();

  /// Clears local auth providers when the user must sign in again.
  Future<void> clearLocalAuthSession() async {
    _clearGoogleGuard(notify: false);
    authNotice = null;
    guestMode = false;
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // The server may already have invalidated the account session.
    }
    try {
      await FirebaseSessionBridge.syncCurrentSession();
    } catch (_) {
      // Local Supabase sign-out must not be undone by Firebase cleanup errors.
    }
    account = null;
    _pendingVerificationEmail = null;
    _pendingEmailChange = null;
    _signOutInProgress = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _googleGuardTimer?.cancel();

    _authSubscription.cancel();

    super.dispose();
  }
}
