import { buildEnvelope } from './envelope';
import type { Env } from './env';
import { pickAdapter } from './providers';

const LIVE_TTL_SECONDS = 120;
const BOARD_TTL_SECONDS = 120;

const JSON_HEADERS: Record<string, string> = {
  'content-type': 'application/json; charset=utf-8',
  'cache-control': 'no-store',
};

function monthKey(): string {
  return `quota:${new Date().toISOString().slice(0, 7)}`;
}

function dayKey(): string {
  return `quota:${new Date().toISOString().slice(0, 10)}`;
}

/**
 * Two ceilings, because the provider's free plan is 500 requests a month and a
 * single evening of refreshing must not spend all of it.
 */
async function quotaExceeded(env: Env): Promise<string | null> {
  const monthly = Number(env.MONTHLY_QUOTA ?? '0');
  if (Number.isFinite(monthly) && monthly > 0) {
    const used = Number((await env.CACHE.get(monthKey())) ?? '0');
    if (used >= monthly) {
      return 'monthly';
    }
  }
  const daily = Number(env.DAILY_QUOTA ?? '0');
  if (Number.isFinite(daily) && daily > 0) {
    const used = Number((await env.CACHE.get(dayKey())) ?? '0');
    if (used >= daily) {
      return 'daily';
    }
  }
  return null;
}

async function countRequest(env: Env): Promise<void> {
  // KV is eventually consistent: these counters are a guard rail, not billing.
  for (const [key, ttl] of [
    [monthKey(), 60 * 60 * 24 * 40],
    [dayKey(), 60 * 60 * 24 * 3],
  ] as const) {
    const used = Number((await env.CACHE.get(key)) ?? '0');
    await env.CACHE.put(key, String(used + 1), { expirationTtl: ttl });
  }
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
  const ceiling = await quotaExceeded(env);
  if (ceiling) {
    return unavailable(
      429,
      'quota_exceeded',
      ceiling === 'daily'
        ? 'The daily request budget for the free plan is used up. It resets at midnight UTC.'
        : 'The monthly request budget for the free plan is used up.',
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

  // isLive === false means the provider answered from a timetable. Calling that
  // "live" would be exactly the dishonesty this project exists to avoid.
  const kind = status.isLive ? 'live' : 'scheduled';

  return new Response(
    JSON.stringify(
      buildEnvelope(status, {
        source: adapter.name,
        kind,
        confidence: status.isLive ? 'high' : 'low',
        fetchedAt: status.lastUpdatedAt,
      }),
    ),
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

export async function handleSchedule(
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
  const ceiling = await quotaExceeded(env);
  if (ceiling) {
    return unavailable(
      429,
      'quota_exceeded',
      ceiling === 'daily'
        ? 'The daily request budget for the free plan is used up. It resets at midnight UTC.'
        : 'The monthly request budget for the free plan is used up.',
    );
  }

  const cacheKey = `schedule:${trainNumber}`;
  const hit = await env.CACHE.get(cacheKey, 'json');
  if (hit) {
    return cachedResponse(hit, {
      source: env.PROVIDER_NAME ?? 'unknown',
      kind: 'scheduled',
      fetchedAt: new Date().toISOString(),
      confidence: 'medium',
    });
  }

  await countRequest(env);
  const adapter = pickAdapter(env.PROVIDER_NAME);
  const schedule = await adapter.schedule(trainNumber, env.PROVIDER_KEY);

  // A schedule changes rarely, so it is cached for a day.
  ctx.waitUntil(
    env.CACHE.put(cacheKey, JSON.stringify(schedule), { expirationTtl: 60 * 60 * 24 }),
  );

  return new Response(
    JSON.stringify(
      buildEnvelope(schedule, { source: adapter.name, kind: 'scheduled', confidence: 'medium' }),
    ),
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
