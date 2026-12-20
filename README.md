# RailPath — Indian Railway Tracker (working title)

An independent Android app for Indian Railways: train and station search, full timetables, offline schedules, and journey reminders. Built with Flutter, designed to run on free and open infrastructure, and built to say exactly where every piece of information came from.

> **Status: working app, still growing.** Train search, timetables, live status, PNR, favourites and offline data are built and released. The Vacant Berths module exists as tested core logic only, with no UI, until its feasibility check passes.
>
> **Scope: personal use.** One user, no public release, zero budget. That is why a
> free API tier is enough: 500 requests a month is about 16 lookups a day, and the
> backend is capped at 450 a month and 15 a day so the quota cannot be spent by
> accident. Cost of the whole stack: **₹0**.

Not affiliated with Indian Railways, CRIS, NTES or IRCTC.

---

## Cost

| Item | Plan | Cost |
|---|---|---|
| Railway data | RailRadar free, 500 requests/month | ₹0 |
| Backend | Cloudflare Workers free, 100,000 requests/day | ₹0 |
| Timetable and stations | data.gov.in, OGD licence | ₹0 |
| Maps | OpenStreetMap | ₹0 |
| Build and releases | GitHub Actions and Releases | ₹0 |

Nothing here needs a card. No subscription will be bought without the owner's
explicit approval.

## What works today

**Seat plan (beta).** A one-tap screen takes a train number, loads its stations
from the offline pack (or the Worker schedule), opens the official IRCTC charts
page inside the app and reads the chart through that page's own session. It shows
the chart status and the coach list with vacant counts. Berth-level fields are
still unverified, so it does **not** show a seat plan yet.

**The offline pack holds only some trains.** It is built from the DataMeet
dataset: 5,208 trains, and only 52 of the 22xxx series. A train that is not in
the pack gets a clear "this train is not in the offline timetable" message
instead of a blank result, and a schedule fallback exists in the Worker
(`/v1/schedule/:train`) for the day the seat-plan flow needs it.


| Feature | State | Note |
|---|---|---|
| Project structure, CI, docs | ✅ Done | Phase 1 |
| App shell, theme, navigation, localisation (en/hi/mr) | 🚧 In progress | Phase 2 |
| Train and station search, full timetable | ✅ Built | Reads the offline pack; needs a pack on the device |
| Offline mode | ✅ Built for timetables | Search and timetables work in airplane mode once the pack is downloaded |
| Saved language and theme | ✅ Built | Written to the device and restored before the first frame |
| Favourites and recent searches | ✅ Built | Kept on the device; a recent search reopens it in one tap |
| Live running status | ✅ Built | RailRadar free plan; screen shows current and next station, delay, progress and provenance |
| PNR status | ✅ Built | Same free plan; per-passenger status, chart status, PNR never stored |
| Seat availability, fare | 📋 Planned | Same plan; schema not wired yet |
| Station search | ✅ Built | 8,989 stations inside the app: type a city, see all its stations, offline |
| Station arrival/departure boards | ⛔ Blocked on schema | Endpoint exists, public response schema not published, so it is not guessed |
| Coach position | 📋 Planned | RailRadar returns it inside the live response |
| Notifications and journey reminders | 📋 Planned | Phase 6 |

The data situation, with sources and prices, is in [`docs/API_SOURCES.md`](docs/API_SOURCES.md)
and [`docs/RESEARCH.md`](docs/RESEARCH.md). Short version: Indian Railways data is
owned by the Ministry of Railways and operated by CRIS; scraping NTES is forbidden
by its terms whoever is doing it; the official channel (Pravah) needs approval; and
independent providers offer a free tier of 500 requests a month. For one person
that free tier is enough, so this project uses it and pays nothing.

The provider key never enters the app. It lives in the Cloudflare Worker as a
secret, and the app talks only to the Worker.

## How the app stays honest

Every railway value the app displays carries metadata: **source**, **timestamp**, and **kind** — `LIVE`, `LAST_REPORTED`, `SCHEDULED`, `ESTIMATED` or `UNAVAILABLE`. The model cannot be built without it, and the badge cannot be hidden. If a data source is not configured, the screen says so and links to the official channel instead of showing a plausible number.

## Repository layout

```
lib/            Flutter application
  core/         theme, config, errors
  models/       data models (every one carries DataMeta)
  services/     provider adapters, notifications, storage
  repositories/ domain repositories over local + remote
  providers/    Riverpod state
  screens/      one folder per module
  widgets/      shared widgets
  navigation/   router
  localization/ en, hi, mr and the registry for more
backend/
  worker/       Cloudflare Worker: the only place a provider key may live
  api/          FastAPI fallback (Render free tier)
scripts/        data pipeline (build the offline timetable pack)
docs/           research, architecture, API sources, roadmap, risks
test/           unit and widget tests
.github/        CI, release, issue and PR templates
```

## Docs

| Document | What it answers |
|---|---|
| [docs/RESEARCH.md](docs/RESEARCH.md) | Which features can be built for free, and why |
| [docs/API_SOURCES.md](docs/API_SOURCES.md) | Every data source: access, licence, limits, cost, status |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Stack, backend, data pipeline, provenance model, security |
| [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) | Requirement IDs with acceptance tests |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Phases 0–11 and exit criteria |
| [docs/RISK_REGISTER.md](docs/RISK_REGISTER.md) | Risks, scores, mitigations, decisions needed |
| [docs/DATA_ATTRIBUTION.md](docs/DATA_ATTRIBUTION.md) | Licences and the exact attribution text |

## Build

Nothing needs to be installed. Every push runs CI, and the debug APK is downloadable from the workflow run's artifacts. Tagged releases publish an APK to **Releases**.

To build locally: Flutter 3.24+ with the Android SDK, then

```bash
flutter create --platforms=android --org in.railpath --project-name railpath .
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The `flutter create` step is only needed the first time, to generate `android/` — that folder is generated, not hand-written, and is committed once it exists.

## Install on an Android phone

1. Open this repository's **Releases** page on the phone.
2. Download the `.apk` from the newest release.
3. Open the downloaded file. Android asks to allow installs from this source — allow it for the browser, then tap **Install**.
4. If Play Protect warns about an unknown developer, tap **Install anyway**. The APK is unsigned until release signing secrets are configured.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Two rules are absolute: no scraping of NTES/IRCTC, and no fabricated railway data.

## Licence

Code: MIT — see [LICENSE](LICENSE).
Data: see [docs/DATA_ATTRIBUTION.md](docs/DATA_ATTRIBUTION.md). Timetable data is from data.gov.in (OGD License India); maps are © OpenStreetMap contributors (ODbL).
