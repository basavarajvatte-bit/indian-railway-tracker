## 2026-12-19 (latest) — Module A/J: favourites and recent searches

**Phase:** 7 (offline library)

**Completed**

- `FavouriteTrain`, `LibraryState`, `LibraryStore` — favourites and the last 20 searches are kept on the device. Both live only in shared preferences: nothing is sent anywhere, and there is no account.
- `LibraryController` — records a search, toggles a favourite, clears the history, and saves on every change.
- Home screen: favourites and recent searches are real lists now, not a "coming soon" line. A recent search reopens the search screen with that query already run.
- Train screen: a star in the app bar adds or removes the train, and the name travels with it so the home list reads properly.
- Search screen accepts an initial query from the route, so tapping a recent search does not require retyping.
- 9 new tests.

**Checks run**

- `flutter analyze` — 0 issues.
- `flutter test` — the full suite passes, including: duplicates move to the front instead of repeating, matching ignores case, empty queries are not recorded, the list is capped at 20 with the oldest dropped, a favourite toggles on and off, a corrupt stored favourites value is ignored rather than fatal, and a malformed favourite object is dropped while the good one is kept.

**Not done**

- The real timetable pack still needs a direct data.gov.in URL.
- Release signing still uses the debug key, so a new version cannot install over the previous one.

**Next**

- Phase 10: a real keystore so updates install over the old app.

---

## 2026-12-19 (latest) — Phase 7 part one: saved settings, station search

**Phase:** 7

**Completed**

- `AppSettings` and `SettingsStore` — language and theme are saved on the device and read in `main()` before the first frame, so the app no longer flashes in English and then switches.
- `SettingsController` — one place that changes and persists a setting.
- Settings screen rewritten against the controller; the old in-memory providers are gone.
- Station search now reads the offline pack: code or name, with coordinates when the pack has them, and the pack's snapshot date as the source.
- 6 new tests (50 total).

**Checks run**

- `flutter analyze` — 0 issues.
- `flutter test` — 50 of 50 pass, including: a fresh install follows the device theme, values survive a save and reload, choosing the device language clears the stored one, an unknown stored theme name falls back to system instead of crashing, and an untranslated language code still resolves to English strings.

**Deliberately not done**

Notifications (Phase 6) need `flutter_local_notifications`, which requires Android core-library desugaring in the Gradle build. That is a build-config change I cannot compile here, so it goes in its own change with a release build to verify it, rather than being bundled with this one.

**Next**

- Real timetable pack: the data.gov.in file needs a direct URL, which their site does not expose to a script.
- Phase 6 notifications.

---

## 2026-12-19 (latest) — Phase 3: offline timetable and search

**Phase:** 3

**Completed**

- `RailPack` — read-only access to the offline SQLite pack: train search by number or name, the full stop list in order, and station search. Provenance comes from the pack's own meta table, so every result carries the snapshot date as its source and is marked `SCHEDULED`, never `LIVE`.
- `PackManager` — owns the file on the device: where it lives, whether it is usable, and a download that writes to a temporary file, refuses anything that is not really SQLite, and only then swaps it in. A half-written download can never replace a working pack.
- Search screen wired to the pack, with a one-tap "Download timetable" card when the phone has none, and a progress line while it downloads.
- Timetable screen: every stop in order, arrival and departure left blank where the source leaves them blank, distance and halt, with the snapshot date at the top.
- Fixture pack built by our own pipeline from a small CSV, committed under `test/fixtures/`, so the database code is tested against a real SQLite file rather than a mock.
- 11 new tests (44 total).

**Checks run**

- `flutter analyze` — 0 issues.
- `flutter test` — 44 of 44 pass, including: search by number and by name, empty query returns nothing, unknown train returns an empty list rather than throwing, the origin has no arrival time and the terminus no departure, station search by code and by name, and a non-SQLite file rejected with a clear message.
- `scripts/build_railpack.py` built the fixture pack (3 trains, 12 stops, 10 stations).

**Not done**

- No real pack is published yet: the data.gov.in download link sits behind their JavaScript app and could not be fetched from here. The pipeline, the workflow and the app-side download are ready; it needs the resource URL set as the `RAILPACK_TIMETABLE_URL` repository variable, then the data-refresh workflow produces the asset.

**Next**

- Publish a real pack, then Phase 6 notifications.

---

## 2026-12-19 (later still) — live status and PNR screens wired to the backend

**Phase:** 4 and 5, app side

**Completed**

- `ApiClient` — one network client for the app, talking only to our Worker. Parses the shared envelope, maps HTTP 429 to a rate-limit failure and 503 to "no authorised source", and refuses to send a request at all when the build has no backend configured.
- `RemoteRailDataProvider` — implements the provider interface over the Worker. It claims live status and PNR, and deliberately does not claim the station board or seat availability, because the Worker does not implement them yet.
- `JourneyRepository` — the seam the screens use.
- Live status screen — train number input with local validation, then current station, next station, delay, progress and the provenance badge. A timetable-only answer shows a notice instead of pretending to be a position.
- PNR screen — local 10-digit validation before any request, per-passenger status, chart status, booking-versus-current status, and a note that the PNR is not stored. With no source configured the screen shows the honest state and no input field at all.
- 14 new localisation keys in English, Hindi and Marathi.
- `http` added as a dependency; no other new packages.

**Checks run**

- `flutter analyze` — 0 issues.
- `flutter test` — 28 of 28 pass, including: envelope parsing, a timetable-only response staying `SCHEDULED`, 503 and 429 mapping to the right failures, an unreadable body becoming a `ServerFailure` instead of a crash, and a build with no backend making no request at all.
- `dart format --set-exit-if-changed` — clean.

**Known issue fixed during the work**

The old PNR widget test asserted that the screen shows a disabled button. That stopped being true once the screen began hiding the input entirely when no source is configured. The test was wrong, not the code, and it was updated to assert the new behaviour.

**Not run**

- No real RailRadar call: that needs the owner's free key.
- No APK build: no Android SDK here; CI builds it.

**Next**

- Phase 3: the offline timetable pack and local search, so train search and timetables work with no network at all.

---

## 2026-12-19 (later) — scope changed to personal use, free tier only

**Phase:** 1, plus the parts of Phases 4 and 5 that the backend can carry

**What changed and why**

The owner confirmed the app is for personal use: one user, no public release, very
few requests. That removes the constraint the whole Phase 0 report was written
around. A provider's free tier — 500 requests a month — is sufficient for one
person, so no paid plan is needed and the cost stays at ₹0.

**Decisions taken**

- **Provider: RailRadar free plan.** It is the only free tier that still includes
  PNR; RailCore removed PNR and seat availability from its free plan in December 2026.
- **RailCore free kept as the fallback adapter**, in case RailRadar's free plan changes.
- **Quota guard:** 450 requests a month and 15 a day, so 500 cannot be spent in one evening.
- **Caching:** live responses cached 120 seconds, station boards 120 seconds.
- **Pravah is no longer required** for personal use. It stays the right move only if
  this ever becomes a public app.

**Files changed**

- `backend/worker/src/providers.ts` — real RailRadar adapter for live status and PNR, using only field names from its published schemas. Station board deliberately not implemented: its schema is not published, and guessing would give a silently empty board.
- `backend/worker/src/routes.ts` — monthly plus daily quota ceilings; a response with `isLive: false` is labelled `SCHEDULED`, never `LIVE`; the provider's own `lastUpdatedAt` becomes the timestamp.
- `backend/worker/src/env.ts`, `wrangler.toml` — provider defaults to railradar, quota 450/month and 15/day, PNR enabled.
- `docs/RESEARCH.md` — new section 0 recording the scope decision and what it changes.
- `docs/API_SOURCES.md` — RailRadar marked as chosen, with the exact fields the adapter reads.
- `docs/ROADMAP.md` — Phases 4 and 5 moved from BLOCKED-DATA to unblocked, with the remaining app-side work named.
- `docs/RISK_REGISTER.md` — R-01 rescored from 25 to 4, with a note that it returns at full severity if the app ever goes public.
- `README.md` — cost table, and the status table now separates "backend ready" from "screen pending".

**Checks run**

- `npx tsc --noEmit` on the Worker, strict mode — clean.
- `flutter analyze` — 0 issues. `flutter test` — 18 of 18 pass.

**Not run**

- No live call to RailRadar: that needs the owner's own free key, which does not exist yet.
- No Worker deployment.

**Next**

- Owner creates a free RailRadar key and stores it with `wrangler secret put PROVIDER_KEY`.
- Phase 4/5 app screens: live status, PNR, route view with provenance badges.

---

# Development log

Newest entry first. Every session records what was done, what was checked, and what is still open.

---

## 2026-12-19 — Phase 0 research and Phase 1 project setup

**Phase:** 0 (complete) and 1 (complete, pending owner review)

**Completed**

- Researched the Indian railway data ecosystem and established, with sources, which features can be built for free and which cannot.
- Chose a free-first architecture: Flutter client, Cloudflare Worker backend holding any provider key, GitHub Actions as the build and data pipeline.
- Created the documentation set (research, API sources, architecture, requirements, roadmap, risk register, attribution).
- Built the Flutter application skeleton: theme, router, home and module screens, `DataMeta` provenance model, provider abstraction with an honest unavailable default, en/hi/mr localisation layer.
- Built the Worker backend and the FastAPI fallback, both returning the same envelope and both refusing to answer without a configured provider.
- Built the offline pack pipeline (`scripts/build_railpack.py`) and tested it against synthetic data.gov.in-style input.
- Added CI: Flutter analyse/test/build, backend typecheck, secret scan, release workflow, weekly data refresh.
- Issue templates, PR template, Dependabot.

**Checks run (all on Flutter 3.50.3 / Dart 3.14.3)**

- `flutter analyze` — 0 issues.
- `flutter test` — 18 of 18 pass (provenance model, provider honesty, en/hi/mr key parity, home, unavailable state, Hindi render).
- `dart format --set-exit-if-changed lib test` — clean, which is what CI enforces.
- `flutter create --platforms=android` — verified it produces a working `android/` folder, so the CI scaffolding step is sound.
- `npx tsc --noEmit` on the Worker under `strict` + `noUncheckedIndexedAccess` — clean.
- FastAPI fallback smoke test — `/v1/health` ok; `/v1/sources` reports every capability false; `/v1/live`, `/v1/board`, `/v1/pnr` all return `503 provider_not_configured`. Exactly the intended behaviour with no key.
- `scripts/build_railpack.py` — happy path with real `Train No.`-style headers and semicolon-delimited input; four failure paths (missing column, unknown column, duplicate stop, unreadable time) all rejected with clear messages. One real bug found and fixed: header normalisation left a trailing underscore, so the actual data.gov.in column names were rejected.

**Not run here**

- `flutter build apk`: the sandbox has no Android SDK. The first CI run is the first real APK build.
- Worker deployment: no Cloudflare account is connected, and nothing should be deployed before the owner decides.

**Known issues**

- `android/` is generated by CI on first run and must be committed afterwards; until then the repo has no Android platform folder.
- Live, PNR, seat availability, station board and coach position have no authorised source. They ship as honest unavailable states.
- Settings are not persisted across restarts yet (Phase 7).

**API status**

- No provider configured. No key exists in the repository or the app.
- Pravah application not yet submitted — needs the owner.

**Cost status**

- ₹0. No paid service is in use and none has been requested.

**Next**

- Owner review of the Phase 0 report.
- Phase 2: brand decision, foundation screens, offline storage layer.
- In parallel: submit the Pravah application and the CRIS permission request.


## 2026-12-20 — verified IRCTC request shapes

Observed on the official page, in a real capture:

- `POST /online-charts/api/trainComposition` body `{trainNo, jDate, boardingStation}`.
  Response: `cdd[]` with `coachName`, `classCode`, `positionFromEngine`,
  `vacantBerths`; `chartStatusResponseDto` with `chartOneFlag`, `chartTwoFlag`,
  `remoteStationCode`, `chartStatus`; plus `trainStartDate`, `chartOneDate`,
  `chartTwoDate`, `remote`, `nextRemote`, `avlRemoteForBooking`.
- `POST /online-charts/api/coachComposition` body `{trainNo, boardingStation,
  remoteStation, trainSourceStation, jDate, coach, cls}`. Response `{bdd[], coachName}`.
- `POST /online-charts/api/vacantBerth` body `{trainNo, boardingStation,
  remoteStation, trainSourceStation, jDate, cls, chartType}`.

**Still unverified:** the fields inside `bdd[]` (berth number, type, occupied
flag, boarding and destination station), the exact meaning of `remote` and
`nextRemote`, and the `vacantBerth` response. Nothing is guessed from these.
