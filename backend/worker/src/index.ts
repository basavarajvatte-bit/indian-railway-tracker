/**
 * RailPath backend — Cloudflare Worker.
 *
 * Its whole reason to exist: a third-party provider key must never ship inside
 * the Android app. The app calls this Worker; the Worker holds the key.
 *
 * Free plan: 100,000 requests/day, 10 ms CPU per invocation. Every handler here
 * is a JSON proxy with caching, so it stays far inside that budget.
 */

import { handleLive, handleBoard, handlePnr, handleSchedule } from './routes';
import { buildEnvelope } from './envelope';
import type { Env } from './env';

export type { Env } from './env';

const CORS_HEADERS: Record<string, string> = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, OPTIONS',
  'access-control-allow-headers': 'content-type, x-railpath-install',
  'access-control-max-age': '86400',
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      ...CORS_HEADERS,
    },
  });
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    // A cheap lock, not a secret: the app sends this header. Anything inside an
    // APK can be forged, so this only stops casual abuse.
    if (request.headers.get('X-RailPath-Install') === null) {
      return new Response(JSON.stringify({ error: 'install_header_required' }), {
        status: 400,
        headers: { 'content-type': 'application/json' },
      });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '') || '/';

    try {
      if (path === '/v1/health') {
        return json({
          status: 'ok',
          version: env.DEPLOY_VERSION ?? 'dev',
          provider: env.PROVIDER_NAME ?? 'none',
          providerConfigured: Boolean(env.PROVIDER_KEY),
          time: new Date().toISOString(),
        });
      }

      if (path === '/v1/sources') {
        const configured = Boolean(env.PROVIDER_KEY);
        return json({
          data: {
            provider: configured ? (env.PROVIDER_NAME ?? 'unknown') : 'none',
            capabilities: {
              liveStatus: configured,
              stationBoard: configured,
              pnr: configured && env.ENABLE_PNR === 'true',
              seatAvailability: false,
              coachPosition: false,
            },
          },
          meta: {
            source: configured ? (env.PROVIDER_NAME ?? 'unknown') : 'none',
            kind: configured ? 'scheduled' : 'unavailable',
            fetchedAt: new Date().toISOString(),
            confidence: 'none',
            cached: false,
          },
        });
      }

      const liveMatch = path.match(/^\/v1\/live\/([0-9]{4,5})$/);
      if (liveMatch && request.method === 'GET') {
        return await handleLive(liveMatch[1] as string, env, ctx);
      }

      const scheduleMatch = path.match(/^\/v1\/schedule\/([0-9]{4,5})$/);
      if (scheduleMatch && request.method === 'GET') {
        return await handleSchedule(scheduleMatch[1] as string, env, ctx);
      }

      const boardMatch = path.match(/^\/v1\/board\/([A-Za-z]{2,5})$/);
      if (boardMatch && request.method === 'GET') {
        return await handleBoard((boardMatch[1] as string).toUpperCase(), env, ctx);
      }

      if (path === '/v1/pnr' && request.method === 'POST') {
        return await handlePnr(request, env, ctx);
      }

      return json(
        buildEnvelope(null, {
          source: 'none',
          kind: 'unavailable',
          error: 'not_found',
          message: `No route for ${request.method} ${path}`,
        }),
        404,
      );
    } catch (error) {
      const message = error instanceof Error ? error.message : 'unknown error';
      return json(
        buildEnvelope(null, {
          source: 'none',
          kind: 'unavailable',
          error: 'internal_error',
          message,
        }),
        500,
      );
    }
  },
};
