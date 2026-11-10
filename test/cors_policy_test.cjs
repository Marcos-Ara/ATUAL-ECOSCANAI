const assert = require('node:assert/strict');
const { test } = require('node:test');

const corsPromise = import('../supabase/functions/_shared/cors.mjs');

test('CORS reflects only the configured EcoScan web origin', async () => {
  const { corsDecision } = await corsPromise;
  const allowed = corsDecision('https://ecoscanai-66682.web.app');
  assert.equal(allowed.allowed, true);
  assert.equal(
    allowed.headers['Access-Control-Allow-Origin'],
    'https://ecoscanai-66682.web.app',
  );

  const denied = corsDecision('https://untrusted.example');
  assert.equal(denied.allowed, false);
  assert.equal('Access-Control-Allow-Origin' in denied.headers, false);
});

test('native clients without Origin are allowed without a wildcard header', async () => {
  const { corsDecision } = await corsPromise;
  const decision = corsDecision(null);
  assert.equal(decision.allowed, true);
  assert.equal('Access-Control-Allow-Origin' in decision.headers, false);
});

test('additional development origins must be explicitly configured', async () => {
  const { corsDecision } = await corsPromise;
  assert.equal(
    corsDecision('http://localhost:5173', 'https://ecoscanai-66682.web.app,http://localhost:5173').allowed,
    true,
  );
  assert.equal(corsDecision('http://localhost:5173').allowed, false);
});
