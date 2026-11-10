const DEFAULT_ORIGIN = 'https://ecoscanai-66682.web.app';

export function corsDecision(origin, configuredOrigins = '') {
  const allowedOrigins = new Set(
    (configuredOrigins || DEFAULT_ORIGIN)
      .split(',')
      .map((value) => value.trim())
      .filter(Boolean),
  );

  const headers = {
    'Access-Control-Allow-Headers':
      'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    Vary: 'Origin',
  };

  if (!origin) return { allowed: true, headers };
  if (!allowedOrigins.has(origin)) return { allowed: false, headers };

  return {
    allowed: true,
    headers: { ...headers, 'Access-Control-Allow-Origin': origin },
  };
}
