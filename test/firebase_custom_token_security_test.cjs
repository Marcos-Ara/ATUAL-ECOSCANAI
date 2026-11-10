const assert = require('node:assert/strict');
const { test } = require('node:test');

const security = import(
  '../supabase/functions/firebase-custom-token/authz.mjs'
);

test('verified MFA factor blocks AAL1 Firebase tokens', async () => {
  const { canIssueFirebaseToken } = await security;
  assert.equal(
    canIssueFirebaseToken(
      { id: 'user-1', factors: [{ status: 'verified' }] },
      { sub: 'user-1', aal: 'aal1' },
    ),
    false,
  );
});

test('verified MFA factor allows AAL2 Firebase tokens for the same user', async () => {
  const { canIssueFirebaseToken } = await security;
  assert.equal(
    canIssueFirebaseToken(
      { id: 'user-1', factors: [{ status: 'verified' }] },
      { sub: 'user-1', aal: 'aal2' },
    ),
    true,
  );
});

test('accounts without a verified factor can keep using Firebase at AAL1', async () => {
  const { canIssueFirebaseToken, firebaseSessionClaims } = await security;
  assert.equal(
    canIssueFirebaseToken(
      { id: 'user-1', factors: [{ status: 'unverified' }] },
      { sub: 'user-1', aal: 'aal1' },
    ),
    true,
  );
  assert.equal(
    canIssueFirebaseToken({ id: 'user-1' }, { sub: 'user-1', aal: 'aal1' }),
    true,
  );
  assert.deepEqual(
    firebaseSessionClaims({ id: 'user-1' }, { sub: 'user-1', aal: 'aal1' }),
    {
      supabase_uid: 'user-1',
      supabase_aal: 'aal1',
      supabase_mfa_required: false,
      supabase_claims_version: 1,
    },
  );
});

test('Firebase claims require current AAL2 for accounts with verified MFA', async () => {
  const { firebaseSessionClaims } = await security;
  const user = { id: 'user-1', factors: [{ status: 'verified' }] };
  assert.equal(
    firebaseSessionClaims(user, { sub: 'user-1', aal: 'aal1' }),
    null,
  );
  assert.deepEqual(
    firebaseSessionClaims(user, { sub: 'user-1', aal: 'aal2' }),
    {
      supabase_uid: 'user-1',
      supabase_aal: 'aal2',
      supabase_mfa_required: true,
      supabase_claims_version: 1,
    },
  );
});

test('a token for another user is rejected regardless of AAL', async () => {
  const { canIssueFirebaseToken } = await security;
  assert.equal(
    canIssueFirebaseToken(
      { id: 'user-1', factors: [] },
      { sub: 'user-2', aal: 'aal2' },
    ),
    false,
  );
});

test('JWT payload decoder accepts base64url and rejects malformed tokens', async () => {
  const { decodeJwtPayload } = await security;
  const payload = Buffer.from(JSON.stringify({ sub: 'user-1', aal: 'aal2' }))
    .toString('base64url');
  assert.deepEqual(decodeJwtPayload(`header.${payload}.signature`), {
    sub: 'user-1',
    aal: 'aal2',
  });
  assert.throws(() => decodeJwtPayload('malformed'), /invalid_jwt/);
});

test('account deletion requires recent authentication, not a token refresh', async () => {
  const { hasRecentAuthentication } = await security;
  assert.equal(
    hasRecentAuthentication(
      { amr: [{ method: 'password', timestamp: 1_000 }] },
      1_300,
    ),
    true,
  );
  assert.equal(
    hasRecentAuthentication(
      { amr: [{ method: 'token_refresh', timestamp: 1_299 }] },
      1_300,
    ),
    false,
  );
  assert.equal(
    hasRecentAuthentication(
      { amr: [{ method: 'oauth', timestamp: 600 }] },
      1_300,
    ),
    false,
  );
  assert.equal(hasRecentAuthentication({ amr: [] }, 1_300), false);
  assert.equal(
    hasRecentAuthentication(
      { amr: [{ method: 'totp', timestamp: 1_361 }] },
      1_300,
    ),
    false,
  );
});
