import { buildEnvelope } from './envelope';
import type { Env } from './env';
import { pickAdapter } from './providers';

const LIVE_TTL_SECONDS = 120;
const BOARD_TTL_SECONDS = 120;

const JSON_HEADERS: Record<string, string> = {
  'content-type': 'application/json; charset=utf-8',
  'cache-control': 'no-store',
};

async function quotaExceeded(env: Env): Promise<boolean> {
  const limit = Number(env.MONTHLY_QUOTA ?? '0');
  if (!Number.isFinite(limit) || limit <= 0) {
    return false;
  }
  const key = `quota:${new Date().toISOString().slice(0, 7)}`;
  const raw = await env.CACHE.get(key);
  return Number(raw ?? '0') >= limit;
}

async function countRequest(env: Env): Promise<void> {
  const key = `quota:${new Date().toISOString().slice(0, 7)}`;
  const raw = await env.CACHE.get(key);
  // KV is eventually consistent: this counter is a guard rail, not billing.
  await env.CACHE.put(key, String(Number(raw ?? '0') + 1), {
    expirationTtl: 60 * 60 * 24 * 40,
  });
}

function unavailable(status: number, error: string, message: string): Response {
  return new Response(
    JSON.stringify(buildEnvelope(null, { source: 'none', kind: 'unavailable', error, message })),
    { status, headers: JSON_HEADERS },
  );
}

function cachedResponse(data: unknown, meta: Record<string, unknown>): Response {
  return new Response(JSON.stringify({ data, meta: { ...meta, cached: true } }), {
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'public, max-age=60' },
  });
}

export async function handleLive(
  trainNumber: string,
  env: Env,
  ctx: ExecutionContext,
): Promise<Response> {
  if (!env.PROVIDER_KEY) {
    return unavailable(
      503,
      'provider_not_configured',
      'No authorised data provider is configured on this deployment.',
    );
  }
  if (await quotaExceeded(env)) {
    return unavailable(
      429,
      'quota_exceeded',
      'This deployment has reached its monthly request quota.',
    );
  }

  const cacheKey = `live:${trainNumber}`;
  const hit = await env.CACHE.get(cacheKey, 'json');
  if (hit) {
    return cachedResponse(hit, {
      source: env.PROVIDER_NAME ?? 'unknown',
      kind: 'live',
      fetchedAt: new Date().toISOString(),
      confidence: 'high',
    });
  }

  await countRequest(env);
  const adapter = pickAdapter(env.PROVIDER_NAME);
  const status = await adapter.live(trainNumber, env.PROVIDER_KEY);

  ctx.waitUntil(
    env.CACHE.put(cacheKey, JSON.stringify(status), { expirationTtl: LIVE_TTL_SECONDS }),
  );

  return new Response(
    JSON.stringify(buildEnvelope(status, { source: adapter.name, kind: 'live', confidence: 'high' })),
    { headers: JSON_HEADERS },
  );
}

export async function handleBoard(
  stationCode: string,
  env: Env,
  ctx: ExecutionContext,
): Promise<Response> {
  if (!env.PROVIDER_KEY) {
    return unavailable(
      503,
      'provider_not_configured',
      'No authorised data provider is configured on this deployment.',
    );
  }

  const cacheKey = `board:${stationCode}`;
  const hit = await env.CACHE.get(cacheKey, 'json');
  if (hit) {
    return cachedResponse(hit, {
      source: env.PROVIDER_NAME ?? 'unknown',
      kind: 'live',
      fetchedAt: new Date().toISOString(),
      confidence: 'medium',
    });
  }

  await countRequest(env);
  const adapter = pickAdapter(env.PROVIDER_NAME);
  const board = await adapter.board(stationCode, env.PROVIDER_KEY);

  ctx.waitUntil(
    env.CACHE.put(cacheKey, JSON.stringify(board), { expirationTtl: BOARD_TTL_SECONDS }),
  );

  return new Response(
    JSON.stringify(buildEnvelope(board, { source: adapter.name, kind: 'live', confidence: 'medium' })),
    { headers: JSON_HEADERS },
  );
}

export async function handlePnr(
  request: Request,
  env: Env,
  ctx: ExecutionContext,
): Promise<Response> {
  if (!env.PROVIDER_KEY || env.ENABLE_PNR !== 'true') {
    return unavailable(
      503,
      'provider_not_configured',
      'No authorised data provider is configured for PNR lookups.',
    );
  }

  let pnr = '';
  try {
    const body = (await request.json()) as { pnr?: unknown };
    pnr = typeof body.pnr === 'string' ? body.pnr.trim() : '';
  } catch {
    pnr = '';
  }

  if (!/^[0-9]{10}$/.test(pnr)) {
    return unavailable(400, 'invalid_pnr', 'A PNR number is 10 digits.');
  }

  await countRequest(env);
  const adapter = pickAdapter(env.PROVIDER_NAME);
  const result = await adapter.pnr(pnr, env.PROVIDER_KEY);

  // PNR is personal data: no cache write, and the number is never logged.
  void ctx;
  return new Response(
    JSON.stringify(
      buildEnvelope(result, { source: adapter.name, kind: 'live', confidence: 'high', cached: false }),
    ),
    { headers: JSON_HEADERS },
  );
}
