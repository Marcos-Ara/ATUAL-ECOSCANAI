const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'lib/services/firebase_session_bridge.dart'),
  'utf8',
);

test('Firebase sync is coalesced only for the same UID and AAL', () => {
  assert.match(source, /_pendingUid == expectedUid/);
  assert.match(source, /_pendingAal == expectedAal/);
  assert.match(source, /static int _syncGeneration = 0/);
});

test('logout clears Firebase and stale requests cannot sign in afterward', () => {
  assert.match(source, /expectedUid == null \|\|/);
  assert.match(source, /final cleanup = clearPreviousFirebaseUser\s*\? auth\.signOut\(\)/);
  assert.match(source, /if \(generation != _syncGeneration\) return false/);
  assert.match(source, /if \(!_sessionStillMatches\(client, expectedUid, expectedAal, generation\)\) \{\s*return false;/);
});

test('existing Firebase sessions are renewed when Supabase assurance claims are stale', () => {
  assert.match(source, /_hasExpectedSecurityClaims\(/);
  assert.match(source, /supabase_claims_version/);
  assert.match(source, /supabase_mfa_required/);
  assert.match(source, /supabase_aal/);
});
