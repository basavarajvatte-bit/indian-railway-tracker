# Roadmap

Each phase ends with a pull request, passing CI, updated docs and a report to the owner. A phase is not started until the previous one is accepted, except where noted.

Legend: `DONE` · `ACTIVE` · `NEXT` · `BLOCKED-DATA` · `DEFERRED`

---

## Phase 0 — Research and feasibility · DONE

Deliverables: `docs/REQUIREMENTS.md`, `docs/RESEARCH.md`, `docs/API_SOURCES.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/RISK_REGISTER.md`.

Exit criteria: the owner reads the report and approves the architecture, the free-first stack and the honest-fallback policy.

**Findings that matter:** reference data is free and licensed; live data, PNR and availability are not, at any usable scale, for free. Everything else follows from that.

---

## Phase 1 — GitHub setup · ACTIVE

- [x] Repository `indian-railway-tracker`, public
- [x] Folder structure per the brief, adapted where needed
- [x] `README.md`, `LICENSE`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`
- [x] Issue templates, pull-request template, Dependabot
- [x] `main` branch; `develop` branch; feature branches per issue
- [x] GitHub Actions: Flutter CI, release build, backend CI, secret scan
- [x] Documentation set
- [ ] GitHub Project board with the phase issues (needs one owner click — see the setup notes in `README.md`)

Exit criteria: a push to `main` runs CI green on an empty-but-real Flutter skeleton.

---

## Phase 2 — Application foundation · NEXT

Flutter project, theme (light/dark, Material 3), navigation, splash, home, bottom navigation, reusable widgets, error/loading/empty states, localisation scaffolding, offline storage layer.

Exit criteria: debug APK installs on a device; home screen renders in English, Hindi and Marathi; widget tests for the four state widgets pass; `flutter analyze` clean.

Decisions needed from the owner: brand name, icon, palette.

---

## Phase 3 — Train search and timetable · NEXT

Reference pack import, drift schema, train/station search, train details, full timetable, running days, favourites, recent searches.

Exit criteria: searching a real train number from the pack returns the correct route in order with halts and distances; the snapshot date is displayed; the whole flow works in airplane mode.

**Dependency:** `scripts/build_railpack.py` must produce a pack from the data.gov.in CSV. The download URL and exact column set are confirmed in this phase, not assumed.

---

## Phase 4 — Live train tracking · UNBLOCKED (free tier, personal use)

Provider interface, normaliser, Worker endpoints, provenance model, route map, caching, rate limiting, quota guard.

The provider question is settled for personal use: a RailRadar free key covers
this, at ₹0. Ships in one of two states:
- **With the free key configured:** real live status, labelled `LIVE` or
  `LAST_REPORTED`, with `SCHEDULED` when the provider answers from a timetable.
- **Without a key:** the module renders the unavailable state with an official link.

Remaining work is the app side: the live status screen, the route view and the
provenance display.

Exit criteria: recorded-fixture tests pass for both states; no code path can render a position without `DataMeta`.

**Action outside the codebase:** create a free RailRadar key and store it with
`wrangler secret put PROVIDER_KEY`. The Pravah application is no longer required for
personal use; it remains the right move only if this ever becomes a public app.

---

## Phase 5 — PNR and seat availability · UNBLOCKED (free tier, personal use)

PNR input and validation, response model, per-passenger display, chart status, privacy controls; availability inputs and fare display.

The Worker already has a working PNR adapter on the free plan. Remaining work is
the app screen: input, per-passenger status, chart status, and the privacy controls.

Exit criteria: PNR never touches disk or logs (test); unavailable state offers the
official channel; a recorded RailRadar response parses into the PNR model.

---

## Phase 6 — Station information and notifications · PARTIAL

Station search and details work now from the reference pack. Arrival/departure boards need a provider. Notifications, preferences, journey reminders and favourite alerts are fully buildable.

Exit criteria: a journey reminder fires offline; permission denial is handled without a dead end.

---

## Phase 7 — Offline and multilingual · NEXT

Local database hardening, pack updates, sync and freshness indicators, English/Hindi/Marathi complete, architecture for more languages.

Exit criteria: no untranslated keys; stale data marked; layout golden tests pass at 320 dp.

---

## Phase 8 — Backend and security · PARTIAL

Worker deployed, secrets configured, rate limiting, quota guard, logging, monitoring, backup strategy for the data pipeline, `SECURITY.md` threats reviewed.

Exit criteria: deployed Worker passes its tests; a key cannot be extracted from the APK; quota guard returns a clean error at the limit.

---

## Phase 9 — Testing and QA

Unit, widget, integration, backend, contract and failure-mode tests: slow network, no network, invalid train numbers, invalid stations, missing data, expired responses, rate limits, bad PNR input.

Exit criteria: the failure matrix in `docs/REQUIREMENTS.md` §2 passes; no critical defect open.

---

## Phase 10 — Android release

Signed APK and AAB from CI, GitHub Release, install instructions for a phone-only owner, versioning.

Exit criteria: the owner installs the release APK on their phone from the release page and completes the smoke checklist.

---

## Phase 11 — Deferred / future

| Item | Why deferred |
|---|---|
| Crowd-sourced GPS positions (opt-in, like RailRadar's model) | Needs a privacy design, consent flow, abuse handling and a server that can take writes. Genuinely the best long-term path to GPS-level accuracy without scraping — but it is a product of its own |
| Historical delay statistics ("this train is late 62% of the time") | Doable from the MIT delay dataset, but must be presented as history, not status |
| Accounts and cross-device sync | No need yet; adds cost and personal data |
| iOS build | Out of scope per brief |
| Self-hosted map tiles | Only if a released app's tile volume outgrows the free provider |

---

## What "done" never means

No phase is closed by shipping a screen that shows plausible-looking numbers we cannot source. A module with no authorised data ships as an honest empty state, and that counts as complete work.
