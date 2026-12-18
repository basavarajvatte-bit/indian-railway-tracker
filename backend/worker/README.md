# RailPath backend (Cloudflare Worker)

The only place a third-party railway API key may live. The Android app holds no
provider key at all.

## Endpoints

| Method | Path | Notes |
|---|---|---|
| GET | `/v1/health` | Version, configured provider, whether a key is present |
| GET | `/v1/sources` | Capability map; the app uses this to decide what to show |
| GET | `/v1/live/:train` | Normalised running status, 120 s cache |
| GET | `/v1/board/:station` | Station arrivals/departures, 120 s cache |
| POST | `/v1/pnr` | PNR in the body, never cached, never logged |

Every response uses one envelope: `{ data, meta }` where `meta` carries
`source`, `kind`, `fetchedAt`, `confidence` and `cached`.

## Deploy

```bash
cd backend/worker
npm install
npx wrangler kv namespace create CACHE      # paste the id into wrangler.toml
npx wrangler secret put PROVIDER_KEY        # the key is never written to a file
npx wrangler deploy
```

Without `PROVIDER_KEY`, every data endpoint returns `503 provider_not_configured`.
That is the intended default: the Worker is deployed and honest, and the app shows
its unavailable state.

## Free-tier budget

100,000 requests/day, 10 ms CPU per invocation. Caching is not an optimisation
here, it is what keeps the deployment inside the free plan. `MONTHLY_QUOTA` in
`wrangler.toml` is a hard guard rail: at the limit the Worker returns `429`
rather than letting the provider bill us.

## What this Worker deliberately does not do

- Store anything. No database, no backups to run, no personal data at rest.
- Log PNR numbers, tokens or request bodies.
- Invent a value when a provider omits a field.
