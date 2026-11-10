const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');

const cleanup = import('../supabase/functions/delete-account/cleanup.mjs');
const cors = import('../supabase/functions/_shared/cors.mjs');
const requestBody = import('../supabase/functions/delete-account/request_body.mjs');
const rules = fs.readFileSync(
  path.join(__dirname, '..', 'firebase/firestore.rules'),
  'utf8',
);
const deletionFunction = fs.readFileSync(
  path.join(__dirname, '..', 'supabase/functions/delete-account/index.ts'),
  'utf8',
);
const authScreen = fs.readFileSync(
  path.join(__dirname, '..', 'lib/screens/auth_screen.dart'),
  'utf8',
);
const recoverySave = authScreen.slice(
  authScreen.indexOf('Future<void> _save() async {'),
  authScreen.indexOf('\n  @override', authScreen.indexOf('Future<void> _save() async {')),
);
const legalDocuments = fs.readFileSync(
  path.join(__dirname, '..', 'lib/legal/legal_documents.dart'),
  'utf8',
);
const deletionScreen = fs.readFileSync(
  path.join(__dirname, '..', 'lib/screens/account_deletion_screen.dart'),
  'utf8',
);
const consentWidget = fs.readFileSync(
  path.join(__dirname, '..', 'lib/widgets/legal_acceptance_checkboxes.dart'),
  'utf8',
);
const deletionPage = fs.readFileSync(
  path.join(__dirname, '..', 'web/account-deletion.html'),
  'utf8',
);
const deletionMigration = fs.readFileSync(
  path.join(
    __dirname,
    '..',
    'supabase/migrations/202611100001_skip_ecoscan_recalc_during_account_deletion.sql',
  ),
  'utf8',
);
const store = fs.readFileSync(
  path.join(__dirname, '..', 'lib/state/ecoscan_store.dart'),
  'utf8',
);
const privacyPage = fs.readFileSync(
  path.join(__dirname, '..', 'web/privacy-policy.html'),
  'utf8',
);
const authSession = fs.readFileSync(
  path.join(__dirname, '..', 'lib/services/auth_session.dart'),
  'utf8',
);
const settingsScreen = fs.readFileSync(
  path.join(__dirname, '..', 'lib/screens/settings_screen.dart'),
  'utf8',
);
const scannerScreen = fs.readFileSync(
  path.join(__dirname, '..', 'lib/screens/scanner_screen.dart'),
  'utf8',
);
const mapScreen = fs.readFileSync(
  path.join(__dirname, '..', 'lib/screens/map_screen.dart'),
  'utf8',
);

test('request body reader stays under its byte limit and cancels overflow', async () => {
  const { readLimitedText, PayloadTooLargeError } = await requestBody;
  const encoder = new TextEncoder();
  const validStream = new ReadableStream({
    start(controller) {
      controller.enqueue(encoder.encode('{"confirm'));
      controller.enqueue(encoder.encode('ation":true}'));
      controller.close();
    },
  });
  assert.equal(await readLimitedText(validStream, 32), '{"confirmation":true}');

  let cancelled = false;
  const oversizedStream = new ReadableStream({
    start(controller) {
      controller.enqueue(encoder.encode('1234'));
      controller.enqueue(encoder.encode('5678'));
    },
    cancel() {
      cancelled = true;
    },
  });
  await assert.rejects(
    readLimitedText(oversizedStream, 4),
    PayloadTooLargeError,
  );
  assert.equal(cancelled, true);
});

test('storage cleanup accepts only direct owner paths and folders', async () => {
  const { ownedStorageEntries } = await cleanup;
  assert.deepEqual(
    ownedStorageEntries(
      [
        { name: 'scan.jpg', id: 'object-id' },
        { name: 'profile', id: null },
        { name: '../other-user.jpg', id: 'unsafe' },
        { name: 'nested/file.jpg', id: 'unsafe' },
        { name: '', id: 'unsafe' },
      ],
      'user-1',
    ),
    {
      files: ['user-1/scan.jpg'],
      folders: ['user-1/profile'],
    },
  );
});

test('cleanup batches object deletions under the Storage API limit', async () => {
  const { batches } = await cleanup;
  const values = Array.from({ length: 2001 }, (_, index) => index);
  assert.deepEqual(batches(values).map((batch) => batch.length), [1000, 1000, 1]);
  assert.deepEqual(batches([]), []);
  assert.throws(() => batches(values, 0), RangeError);
});

test('Edge Function CORS allows the app origin and rejects arbitrary sites', async () => {
  const { corsDecision } = await cors;
  assert.equal(corsDecision('https://ecoscanai-66682.web.app').allowed, true);
  assert.equal(corsDecision('https://attacker.example').allowed, false);
  assert.equal(corsDecision(null).allowed, true);
  const configured = corsDecision('https://preview.example', 'https://preview.example,https://prod.example');
  assert.equal(configured.allowed, true);
  assert.equal(configured.headers['Access-Control-Allow-Origin'], 'https://preview.example');
  assert.equal(configured.headers['Access-Control-Allow-Origin'] === '*', false);
});

test('Firestore denies all client access while Firebase account backup is disabled', () => {
  assert.match(rules, /match \/\{document=\*\*\}[\s\S]*allow read, write: if false/);
  assert.doesNotMatch(rules, /allow read: if ownsUser\(userId\)/);
  const mobileConfig = JSON.parse(
    fs.readFileSync(path.join(__dirname, '..', 'config/mobile.json'), 'utf8'),
  );
  assert.equal(mobileConfig.FIREBASE_BACKUP_ENABLED, false);
});

test('account deletion is session-bound and removes both cloud and local data paths', () => {
  assert.match(deletionFunction, /confirmation !== 'DELETE_MY_ACCOUNT'/);
  assert.match(deletionFunction, /declaredLength > 2048/);
  assert.match(deletionFunction, /readLimitedText\(request\.body, 2048\)/);
  assert.doesNotMatch(deletionFunction, /request\.text\(\)/);
  assert.ok(
    deletionFunction.indexOf('/auth/v1/user') <
      deletionFunction.indexOf('readLimitedText(request.body'),
  );
  assert.match(deletionFunction, /Object\.keys\(body\)\.length !== 1/);
  assert.match(deletionFunction, /\/auth\/v1\/user/);
  assert.match(deletionFunction, /storage\/v1\/object\/list/);
  assert.match(deletionFunction, /storage\/v1\/object\//);
  assert.match(deletionFunction, /firestore\.googleapis\.com/);
  assert.match(deletionFunction, /accounts:delete/);
  assert.match(deletionFunction, /auth\/v1\/admin\/users/);
  assert.match(deletionFunction, /hasRecentAuthentication\(claims\)/);
  assert.match(deletionFunction, /reauthentication_required/);
  assert.doesNotMatch(deletionFunction, /Access-Control-Allow-Origin['"]\s*:\s*['"]\*['"]/);
});

test('Supabase deletion marks the parent row before cascades and skips recalculation', () => {
  assert.match(deletionMigration, /before delete on auth\.users/i);
  assert.match(
    deletionMigration,
    /set_config\(\s*'ecoscan\.deleting_user_id'/,
  );
  assert.match(deletionMigration, /current_setting\('ecoscan\.deleting_user_id', true\)/g);
  assert.match(deletionMigration, /return old/);
  assert.match(deletionMigration, /return new/);
});

test('registration requires separate unchecked terms and privacy acknowledgements', () => {
  assert.match(authScreen, /bool _termsAccepted = false/);
  assert.match(authScreen, /bool _privacyAcknowledged = false/);
  assert.match(authScreen, /termsAccepted: _termsAccepted/);
  assert.match(authScreen, /privacyAcknowledged: _privacyAcknowledged/);
  assert.match(consentWidget, /Aceito os Termos de Uso/);
  assert.match(consentWidget, /Li a Política de Privacidade/);
  assert.match(legalDocuments, /Marcos Vinicius Araujo Silva/);
  assert.match(legalDocuments, /mmmarcosviniciusaraujo@gmail\.com/);
  assert.match(legalDocuments, /account-deletion\.html/);
  assert.match(legalDocuments, /não oferece compras internas ou assinaturas/i);
  assert.match(deletionPage, /Solicitar por e-mail/);
  assert.match(deletionPage, /Excluir conta e dados/);
  assert.match(deletionPage, /privacy-policy\.html/);
  assert.match(privacyPage, /Marcos Vinicius Araujo Silva/);
  assert.match(privacyPage, /mmmarcosviniciusaraujo@gmail\.com/);
  assert.match(privacyPage, /Supabase/);
  assert.match(privacyPage, /Firebase/);
  assert.doesNotMatch(authSession, /legal_accepted_at/);
});

test('password recovery rejects overlapping submits', () => {
  assert.match(recoverySave, /if \(_busy\) return;/);
  assert.match(authScreen, /if \(email\.isEmpty\)/);
  assert.match(authScreen, /Digite um e-mail válido para receber o link\./);
  assert.match(settingsScreen, /entre novamente e saia da conta outra vez/);
  assert.match(deletionScreen, /_completed = true/);
  assert.match(deletionScreen, /Sua conta e os dados associados foram excluídos\./);
  assert.match(deletionScreen, /'Concluir'/);
});

test('account deletion prevents duplicate confirmation and back navigation while deleting', () => {
  assert.match(deletionScreen, /if \(_busy \|\| _confirming\) return;/);
  assert.match(deletionScreen, /if \(_busy \|\| _signingOut\) return;/);
  assert.match(deletionScreen, /_busy \|\| _signingOut/);
  assert.match(deletionScreen, /PopScope\(/);
  assert.match(deletionScreen, /canPop: !_busy/);
  assert.match(deletionScreen, /Aguarde a conclusão da exclusão antes de sair/);
  assert.match(deletionScreen, /localFilesCleared = await store\.clearDeletedAccountData/);
  assert.match(deletionScreen, /Sair e entrar novamente/);
  assert.match(deletionScreen, /Navigator\.of\(context\)\.popUntil\(\(route\) => route\.isFirst\)/);
  assert.match(deletionScreen, /await auth\.clearLocalAuthSession\(\)/);
  assert.match(deletionScreen, /A sessão foi encerrada neste aparelho/);
});

test('service-account keys are excluded from packaged source by ignore rules', () => {
  const ignore = fs.readFileSync(path.join(__dirname, '..', '.gitignore'), 'utf8');
  assert.match(ignore, /^\*-firebase-adminsdk-\*\.json$/m);
  assert.match(ignore, /^service-account\*\.json$/m);
});

test('local deletion reports failed preference removal instead of claiming success', () => {
  assert.match(store, /if \(!await _preferences\.remove\(key\)\) allPreferencesCleared = false/);
  assert.match(store, /return localFilesCleared && allPreferencesCleared/);
  assert.match(store, /'ecoscan\.dark', 'ecoscan\.sounds', 'ecoscan\.notices'/);
  assert.match(store, /getString\('ecoscan\.guest_data_migrated_to\.v1'\) == uid/);
  assert.match(store, /keys\.add\('ecoscan\.guest_data_migrated_to\.v1'\)/);
});

test('logout blocks repeats and explains local-only sign-out if offline', () => {
  assert.match(authSession, /if \(_signOutInProgress\) return/);
  assert.match(settingsScreen, /auth\.clearLocalAuthSession\(\)/);
  assert.match(settingsScreen, /sessão remota pode continuar ativa/i);
});

test('location and camera permissions are explained at the feature entry point', () => {
  assert.match(mapScreen, /Encontrar EcoPontos próximos/);
  assert.match(scannerScreen, /A câmera é usada enquanto o scanner está aberto/);
  assert.match(scannerScreen, /Você ainda pode escolher uma foto/);
});
