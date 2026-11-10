import { corsDecision } from '../_shared/cors.mjs';
import { batches, ownedStorageEntries } from './cleanup.mjs';
import {
  PayloadTooLargeError,
  readLimitedText,
} from './request_body.mjs';
import {
  canIssueFirebaseToken,
  decodeJwtPayload,
  hasRecentAuthentication,
} from '../firebase-custom-token/authz.mjs';

const base64Url = (bytes: Uint8Array) => {
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll('+', '-').replaceAll('/', '_')
    .replaceAll('=', '');
};

const encodeJson = (value: unknown) =>
  base64Url(new TextEncoder().encode(JSON.stringify(value)));

const privateKeyBytes = (pem: string) => {
  const normalized = pem.replaceAll('\\n', '\n');
  const content = normalized
    .replace('-----BEGIN PRIVATE KEY-----', '')
    .replace('-----END PRIVATE KEY-----', '')
    .replaceAll(/\s/g, '');
  return Uint8Array.from(atob(content), (char) => char.charCodeAt(0));
};

const jsonResponse = (
  body: unknown,
  status: number,
  corsHeaders: Record<string, string>,
) => new Response(JSON.stringify(body), {
  status,
  headers: { ...corsHeaders, 'Content-Type': 'application/json' },
});

const safeApiError = async (response: Response) => {
  try {
    const body = await response.json();
    if (typeof body?.error?.message === 'string') return body.error.message;
    return typeof body?.message === 'string' ? body.message : '';
  } catch (_) {
    return '';
  }
};

const serviceAccountAccessToken = async (
  serviceAccount: Record<string, string>,
) => {
  const now = Math.floor(Date.now() / 1000);
  const assertionBody = `${encodeJson({ alg: 'RS256', typ: 'JWT' })}.${encodeJson({
    iss: serviceAccount.client_email,
    sub: serviceAccount.client_email,
    aud: 'https://oauth2.googleapis.com/token',
    scope: 'https://www.googleapis.com/auth/cloud-platform',
    iat: now,
    exp: now + 3600,
  })}`;
  const signingKey = await crypto.subtle.importKey(
    'pkcs8',
    privateKeyBytes(serviceAccount.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    signingKey,
    new TextEncoder().encode(assertionBody),
  );
  const assertion = `${assertionBody}.${base64Url(new Uint8Array(signature))}`;
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!response.ok) throw new Error('firebase_access_token_failed');
  const tokenBody = await response.json();
  if (typeof tokenBody.access_token !== 'string') {
    throw new Error('firebase_access_token_failed');
  }
  return tokenBody.access_token as string;
};

const storageHeaders = (serviceKey: string) => ({
  apikey: serviceKey,
  Authorization: `Bearer ${serviceKey}`,
  'Content-Type': 'application/json',
});

const deleteUserStorage = async (
  supabaseUrl: string,
  serviceKey: string,
  bucket: string,
  uid: string,
) => {
  const pendingFolders = [uid];
  const visitedFolders = new Set<string>();
  const objectPaths: string[] = [];

  while (pendingFolders.length > 0) {
    const prefix = pendingFolders.pop()!;
    if (visitedFolders.has(prefix)) continue;
    visitedFolders.add(prefix);

    for (let offset = 0; ; offset += 1000) {
      const response = await fetch(
        `${supabaseUrl}/storage/v1/object/list/${encodeURIComponent(bucket)}`,
        {
          method: 'POST',
          headers: storageHeaders(serviceKey),
          body: JSON.stringify({
            prefix: `${prefix}/`,
            limit: 1000,
            offset,
            sortBy: { column: 'name', order: 'asc' },
          }),
        },
      );
      if (response.status === 404) return;
      if (!response.ok) throw new Error('supabase_storage_list_failed');
      const entries = await response.json();
      if (!Array.isArray(entries)) throw new Error('supabase_storage_list_failed');

      const { files, folders } = ownedStorageEntries(entries, prefix);
      objectPaths.push(...files);
      pendingFolders.push(...folders);
      if (entries.length < 1000) break;
    }
  }

  for (const batch of batches(objectPaths)) {
    const response = await fetch(
      `${supabaseUrl}/storage/v1/object/${encodeURIComponent(bucket)}`,
      {
        method: 'DELETE',
        headers: storageHeaders(serviceKey),
        body: JSON.stringify({ prefixes: batch }),
      },
    );
    if (!response.ok) throw new Error('supabase_storage_delete_failed');
  }
};

const deleteFirebaseData = async (
  projectId: string,
  uid: string,
  accessToken: string,
) => {
  const documentPath = [
    'users',
    encodeURIComponent(uid),
    'state',
    'latest_action',
  ].join('/');
  const firestoreResponse = await fetch(
    `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/databases/(default)/documents/${documentPath}`,
    { method: 'DELETE', headers: { Authorization: `Bearer ${accessToken}` } },
  );
  if (!firestoreResponse.ok && firestoreResponse.status !== 404) {
    throw new Error('firebase_firestore_delete_failed');
  }

  const authResponse = await fetch(
    `https://identitytoolkit.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/accounts:delete`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ localId: uid, targetProjectId: projectId }),
    },
  );
  if (!authResponse.ok) {
    const message = await safeApiError(authResponse);
    if (!message.includes('USER_NOT_FOUND')) {
      throw new Error('firebase_auth_delete_failed');
    }
  }
};

Deno.serve(async (request) => {
  const cors = corsDecision(
    request.headers.get('Origin'),
    Deno.env.get('CORS_ALLOWED_ORIGINS') ?? '',
  );
  if (!cors.allowed) return new Response(null, { status: 403, headers: cors.headers });
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: cors.headers });
  }
  if (request.method !== 'POST') {
    return jsonResponse({ error: 'method_not_allowed' }, 405, cors.headers);
  }

  const authorization = request.headers.get('Authorization') ?? '';
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match || match[1].length > 16384) {
    return jsonResponse({ error: 'missing_supabase_session' }, 401, cors.headers);
  }

  const declaredLength = Number(request.headers.get('Content-Length') ?? '0');
  if (Number.isFinite(declaredLength) && declaredLength > 2048) {
    return jsonResponse({ error: 'invalid_request' }, 413, cors.headers);
  }

  const supabaseUrl = (Deno.env.get('SUPABASE_URL') ?? '').replace(/\/$/, '');
  let publishableKey = Deno.env.get('SUPABASE_ANON_KEY') ??
    Deno.env.get('SUPABASE_PUBLISHABLE_KEY') ?? '';
  try {
    const keys = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}');
    if (!publishableKey && typeof keys.default === 'string') {
      publishableKey = keys.default;
    }
  } catch (_) {
    // Older Supabase projects expose a single anon/publishable key.
  }
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const serviceAccountJson = Deno.env.get('FIREBASE_SERVICE_ACCOUNT') ?? '';
  if (!supabaseUrl || !publishableKey || !serviceKey || !serviceAccountJson) {
    return jsonResponse({ error: 'server_not_configured' }, 503, cors.headers);
  }

  try {
    const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: {
        apikey: publishableKey,
        Authorization: `Bearer ${match[1]}`,
      },
    });
    if (!userResponse.ok) {
      return jsonResponse({ error: 'invalid_supabase_session' }, 401, cors.headers);
    }
    const user = await userResponse.json();
    if (typeof user.id !== 'string' || !user.id) {
      return jsonResponse({ error: 'invalid_supabase_user' }, 401, cors.headers);
    }
    let claims: Record<string, unknown>;
    try {
      claims = decodeJwtPayload(match[1]);
    } catch (_) {
      return jsonResponse({ error: 'invalid_supabase_session' }, 401, cors.headers);
    }
    if (!canIssueFirebaseToken(user, claims)) {
      return jsonResponse({ error: 'mfa_required' }, 403, cors.headers);
    }
    if (!hasRecentAuthentication(claims)) {
      return jsonResponse({ error: 'reauthentication_required' }, 403, cors.headers);
    }

    let body: unknown;
    try {
      body = JSON.parse(await readLimitedText(request.body, 2048));
    } catch (error) {
      const tooLarge = error instanceof PayloadTooLargeError;
      return jsonResponse(
        { error: 'invalid_request' },
        tooLarge ? 413 : 400,
        cors.headers,
      );
    }
    if (
      body === null || typeof body !== 'object' ||
      Array.isArray(body) || Object.keys(body).length !== 1 ||
      (body as Record<string, unknown>).confirmation !== 'DELETE_MY_ACCOUNT'
    ) {
      return jsonResponse({ error: 'confirmation_required' }, 400, cors.headers);
    }

    const serviceAccount = JSON.parse(serviceAccountJson);
    const projectId = Deno.env.get('FIREBASE_PROJECT_ID') ?? serviceAccount.project_id;
    if (
      typeof serviceAccount.private_key !== 'string' ||
      typeof serviceAccount.client_email !== 'string' ||
      serviceAccount.project_id !== projectId
    ) {
      return jsonResponse({ error: 'firebase_project_mismatch' }, 503, cors.headers);
    }

    // Delete private user files first. A failure leaves the account available
    // so the user can retry the idempotent operation.
    await deleteUserStorage(supabaseUrl, serviceKey, 'ecoscan-account-data', user.id);
    await deleteUserStorage(supabaseUrl, serviceKey, 'ecoscan-training', user.id);

    const accessToken = await serviceAccountAccessToken(serviceAccount);
    await deleteFirebaseData(projectId, user.id, accessToken);

    // Auth-owned rows cascade from auth.users; Storage objects were removed
    // through the Storage API above so no physical files are orphaned.
    const deleteResponse = await fetch(
      `${supabaseUrl}/auth/v1/admin/users/${encodeURIComponent(user.id)}`,
      {
        method: 'DELETE',
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );
    if (!deleteResponse.ok) throw new Error('supabase_account_delete_failed');

    return jsonResponse({ deleted: true }, 200, cors.headers);
  } catch (_) {
    // Do not return credentials, provider responses, or raw user data.
    return jsonResponse({ error: 'account_deletion_failed' }, 500, cors.headers);
  }
});
