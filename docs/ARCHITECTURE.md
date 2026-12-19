# Architecture

**Status:** proposed, awaiting owner approval
**Constraint that shapes everything:** zero budget, and no authorised live-data source yet.

---

## 1. Design principles

1. **The phone never holds a provider key.** Every call to a third-party railway API goes through our own thin backend, which holds the key as a secret. A decompiled APK reveals nothing.
2. **Provider-agnostic.** A single `RailDataProvider` interface with capability flags. Adding RailCore, RailRadar, Pravah or a future official API means writing one adapter file — no screen changes.
3. **Provenance is part of the data, not a UI afterthought.** Every payload carries `source`, `fetchedAt`, `kind` and `confidence`. The UI cannot render a value without them.
4. **Honest emptiness beats a plausible guess.** A capability that is not configured renders an explicit "unavailable" state with a link to the official channel.
5. **Offline is the default, network is the upgrade.** The timetable lives in a local SQLite database; the app is useful with no connection at all.
6. **Free-first, replaceable.** Every free component has a documented paid escape hatch, so growth is a config change, not a rewrite.

---

## 2. System overview

```
┌────────────────────────────────────────────────────────────────┐
│  Flutter Android app                                           │
│                                                                │
│  UI (Material 3, light/dark, en/hi/mr)                         │
│        │                                                       │
│  Riverpod providers  ──►  Repositories  ──►  Data sources      │
│                              │                 ├── Local SQLite (drift)
│                              │                 ├── Remote: our Worker
│                              │                 └── Bundled assets
│  Services: notifications (FCM + local), settings, sync         │
└────────────────────────────────────────────────────────────────┘
                              │  HTTPS, install-scoped token
                              ▼
┌────────────────────────────────────────────────────────────────┐
│  Cloudflare Worker  (backend/, TypeScript)                     │
│                                                                │
│  /v1/live/:train      /v1/pnr/:pnr      /v1/board/:station     │
│  /v1/health           /v1/sources                              │
│                                                                │
│  ├── Provider adapters (RailCore | RailRadar | Pravah | none)   │
│  ├── Response normaliser → one internal schema                 │
│  ├── Cache (KV + Cache API) with per-endpoint TTL              │
│  ├── Per-install rate limiting and quota guards                │
│  └── Secrets: PROVIDER_KEY (Worker secret, never in git)       │
└────────────────────────────────────────────────────────────────┘
                              │
                              ▼
        Third-party provider  (only if a key is configured)

┌────────────────────────────────────────────────────────────────┐
│  GitHub Actions — data pipeline (weekly, or manual)            │
│  data.gov.in CSV + DataMeet stations                           │
│      → validate → normalise → build railpack.sqlite            │
│      → publish as a GitHub Release asset                       │
│  App downloads the pack on first run / on Wi-Fi                │
└────────────────────────────────────────────────────────────────┘
```

---

## 3. Client stack

| Concern | Choice | Why |
|---|---|---|
| Framework | Flutter (stable channel) + Dart 3 | Required by the brief; single codebase, Material 3 |
| State | `flutter_riverpod` | Testable, no BuildContext coupling, easy to swap providers |
| Routing | `go_router` | Declarative, deep-link friendly |
| Local database | `drift` over SQLite | Type-safe queries, migrations, good for 170k+ schedule rows |
| HTTP | `dio` + interceptors | Timeouts, retries, logging without leaking PII |
| Maps | `flutter_map` + raster tiles | Open-source, OSM-compatible, no API key, no billing |
| Notifications | `firebase_messaging` + `flutter_local_notifications` | Push for alerts, local for reminders that must work offline |
| Localisation | `flutter_localizations` + ARB files | Official path; adding a language is one ARB file plus a row in a list |
| Secure storage | `flutter_secure_storage` | Install token and any user secrets in Android Keystore |
| Connectivity | `connectivity_plus` | Drives the "you are offline" banner and sync retry |

Folder layout is the one in the brief, extended where needed:

```
lib/
├── core/            config, theme, constants, error types, result types
├── models/          plain Dart models with fromJson/toJson
├── services/        notification, sync, storage, clock
├── providers/       riverpod providers (state)
├── repositories/    one per domain, hides local+remote behind one API
├── screens/         one folder per module (home, search, live, pnr, ...)
├── widgets/         reusable, stateless where possible
├── navigation/      router + route names
└── localization/    ARB files + generated bindings
```

---

## 4. Backend

**Primary: Cloudflare Worker.** Free plan gives 100,000 requests/day, 10 ms CPU per invocation, 128 MB memory, and free unlimited static-asset requests. It never sleeps and needs no card.

The 10 ms CPU budget is the only real constraint, and a JSON proxy stays far inside it: parse, normalise, write cache, respond. Anything heavier (bulk imports, long jobs) belongs in GitHub Actions, not in the request path.

Endpoints:

| Endpoint | Purpose | Cache TTL |
|---|---|---|
| `GET /v1/health` | Liveness, deployed version, configured provider name | none |
| `GET /v1/sources` | Which capabilities are live, and each one's source and limits | 5 min |
| `GET /v1/live/:train` | Normalised running status | 120 s |
| `GET /v1/board/:station` | Station arrivals/departures | 120 s |
| `GET /v1/pnr/:pnr` | PNR status, never logged, never cached | none |

Every response has the same envelope:

```json
{
  "data": { "...": "..." },
  "meta": {
    "source": "railcore",
    "kind": "LIVE",
    "fetchedAt": "2026-12-19T09:41:00Z",
    "confidence": "high",
    "cached": false
  }
}
```

`kind` is one of `LIVE` (reported by the operator), `LAST_REPORTED` (older than the freshness window), `SCHEDULED` (timetable only), `ESTIMATED` (computed by us, and said so), `UNAVAILABLE`.

**Fallback: FastAPI on Render.** The `backend/api` folder holds a FastAPI implementation of the same contract, for the day the Worker's daily cap or CPU limit becomes binding. Render's free web service gives 750 instance hours/month but sleeps after 15 minutes idle and takes about a minute to wake, which is acceptable for a pilot and not for a released app.

**No database in v1.** The Worker caches; it does not store. That removes an entire class of cost, backup and privacy problems. If accounts are ever added, Supabase free is the documented option, with the caveat that free projects pause after a week of inactivity.

---

## 5. Data pipeline

```
data.gov.in timetable CSV ─┐
DataMeet stations CSV ─────┼─► scripts/build_railpack.py
OSM route geometry ────────┘        │
                                    ├── column validation (fails loudly)
                                    ├── normalisation (station codes, times, days)
                                    ├── integrity checks (referential, monotonic stop order)
                                    └── railpack.sqlite  (+ manifest.json with hashes)
                                              │
                                              ▼
                              GitHub Release asset "railpack-v<n>"
                                              │
                                              ▼
                              App: download, verify sha256, swap atomically
```

Why a release asset rather than a database server: it is free, versioned, immutable, downloadable by URL, and works with `git` out of the way. The manifest carries the snapshot date, row counts and licence, which the app displays.

---

## 6. Data provenance model (the part that makes this app honest)

```dart
enum DataKind { live, lastReported, scheduled, estimated, unavailable }

class DataMeta {
  final String source;      // "railcore", "data.gov.in 2017 snapshot", ...
  final DataKind kind;
  final DateTime fetchedAt;
  final Confidence confidence;
  final bool cached;
}
```

Rules enforced in code, not by convention:

- A `TrainStatus` object **cannot** be constructed without `DataMeta`.
- The status widget renders the provenance badge unconditionally. There is no "hide badge" flag.
- `DataKind.estimated` requires a non-empty `estimateMethod` string, so we can never present a computed guess as a report.
- If a provider does not support a capability, the repository returns `CapabilityUnavailable`, and the screen shows the official-link fallback.

---

## 7. Security

| Risk | Control |
|---|---|
| Provider key leaking from APK | Key lives only in Worker secrets; the app has no third-party keys at all |
| Abuse of our Worker as a free proxy | Per-install token issued on first run, per-token rate limit, origin/version checks, hard monthly quota guard |
| PNR (personal data) leakage | PNR is sent in a POST body, never in a URL, never logged, never cached, never written to disk |
| Secret in git | `.gitignore` for `.env`/keystore, CI secret scan, and a rule that no workflow echoes secrets |
| Supply chain | Dependabot on pub, npm and GitHub Actions; pinned action versions |
| Malicious data in CSV | Pipeline validates types and ranges; the app treats all remote data as untrusted input |

No analytics SDK in v1. No accounts. No personal data stored beyond what the user explicitly saves (favourites, recent searches, which are local only).

---

## 8. CI/CD

| Workflow | Trigger | Does |
|---|---|---|
| `flutter-ci.yml` | push, PR | format check → `flutter analyze` → `flutter test` → build debug APK → upload artifact |
| `android-release.yml` | tag `v*` | build release APK + AAB, sign if secrets present, attach to a GitHub Release |
| `backend-ci.yml` | push touching `backend/` | typecheck, lint, unit tests for the Worker |
| `data-refresh.yml` | weekly cron + manual | build railpack, publish release asset |
| `secret-scan.yml` | push, PR | gitleaks over the diff |

Signing: keystore and passwords come from repository secrets (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`). If they are absent, the release workflow builds an **unsigned** APK and says so in the release notes — it never invents a signature.

---

## 9. Why not the alternatives

| Alternative | Why not now |
|---|---|
| Everything in the app, calling providers directly | Puts a provider key in the APK. Non-negotiable. |
| Firebase as the whole backend | Vendor lock-in for features a Worker does for free; Firestore reads are the expensive part |
| Supabase as the backend | Free projects pause after a week idle; we have no data that needs Postgres yet |
| Render free only | 15-minute spin-down adds a minute to the first request of every session |
| Scrape NTES for live status | Breaks the terms and the project's own rules. Refused. |
| Ship a paid provider's free tier to users | 500 requests/month is 16 lookups a day for everyone. Dishonest to present as a working feature. |

---

## 10. Decisions still open

1. Brand name, icon and palette (Phase 2, needs owner sign-off).
2. Tile provider for the released app (free-tier third party vs self-hosted OSM style).
3. Whether the release build ships with the live module visible-but-unavailable, or hidden behind a "beta" flag until a provider is approved.
4. Whether to pursue Pravah before or after Phase 2 (recommendation: start the application now, in parallel, since approval time is outside our control).


---

## 11. Vacant Berths module (added 19 Dec 2026)

A deliberate exception to the "no scraping" rule, scoped by the owner and enforced
in code.

```
UI (hidden until Phase 0 passes)
  └── VacancyEngine  (pure Dart: gaps, seat hopping)   ← fully unit-tested
  └── ChartRateLimiter (30/min, 2 s gap, 1 retry, 10 min cache)
  └── IrctcAllowlist  (refuses anything that is not a read-only chart path)
        └── fetch: Strategy A, direct HTTPS from the phone
                   Strategy B, in-app WebView where the user signs in
```

Two rules that are not negotiable:

1. **A gap is a gap.** Vacancies separated by an occupied stretch are never merged,
   because the passenger would have nowhere to sit in between.
2. **Unknown is never vacant.** If the chart does not say, the berth is shown as
   unknown, and no plan is built from it.
