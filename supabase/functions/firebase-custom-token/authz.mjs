export function decodeJwtPayload(token) {
  const segments = token.split('.');
  if (segments.length !== 3 || !segments[1]) {
    throw new Error('invalid_jwt');
  }

  const base64 = segments[1].replaceAll('-', '+').replaceAll('_', '/');
  const padded = base64.padEnd(base64.length + ((4 - base64.length % 4) % 4), '=');
  const binary = atob(padded);
  const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));
  const claims = JSON.parse(new TextDecoder().decode(bytes));
  if (claims === null || typeof claims !== 'object' || Array.isArray(claims)) {
    throw new Error('invalid_jwt_payload');
  }
  return claims;
}

export function canIssueFirebaseToken(user, claims) {
  if (
    user === null || typeof user !== 'object' ||
    typeof user.id !== 'string' || !user.id ||
    claims === null || typeof claims !== 'object' ||
    claims.sub !== user.id
  ) {
    return false;
  }

  const hasVerifiedFactor = userHasVerifiedFactor(user);

  // MFA is optional for accounts without an enrolled verified factor. Once a
  // factor is verified, the server requires the signed JWT to carry aal2.
  return !hasVerifiedFactor || claims.aal === 'aal2';
}

export function userHasVerifiedFactor(user) {
  const factors = user && typeof user === 'object' && Array.isArray(user.factors)
    ? user.factors
    : [];
  return factors.some(
    (factor) => factor !== null && typeof factor === 'object' &&
      factor.status === 'verified',
  );
}

export function firebaseSessionClaims(user, claims) {
  if (!canIssueFirebaseToken(user, claims)) return null;
  return {
    supabase_uid: user.id,
    supabase_aal: typeof claims.aal === 'string' ? claims.aal : 'aal1',
    supabase_mfa_required: userHasVerifiedFactor(user),
    supabase_claims_version: 1,
  };
}

export function hasRecentAuthentication(
  claims,
  nowSeconds = Math.floor(Date.now() / 1000),
  maxAgeSeconds = 600,
) {
  if (
    claims === null || typeof claims !== 'object' ||
    !Array.isArray(claims.amr)
  ) {
    return false;
  }

  return claims.amr.some((entry) => {
    if (
      entry === null || typeof entry !== 'object' ||
      typeof entry.method !== 'string' || entry.method === 'token_refresh' ||
      !Number.isInteger(entry.timestamp)
    ) {
      return false;
    }
    const ageSeconds = nowSeconds - entry.timestamp;
    return ageSeconds >= -60 && ageSeconds <= maxAgeSeconds;
  });
}
