# RailPath — Indian Railway Tracker (working title)

An independent Android app for Indian Railways: train and station search, full timetables, offline schedules, and journey reminders. Built with Flutter, designed to run on free and open infrastructure, and built to say exactly where every piece of information came from.

> **Status: early.** This repository is at the end of Phase 1 (project setup). There is no released APK yet. The timetable reference data is a published government snapshot from 2015/2017, and there is **no live-train, PNR or seat-availability data source configured**. Those screens show an honest "not available" state. Please read [What works today](#what-works-today) before expecting app-store behaviour.

Not affiliated with Indian Railways, CRIS, NTES or IRCTC.

---

## What works today

| Feature | State | Note |
|---|---|---|
| Project structure, CI, docs | ✅ Done | Phase 1 |
| App shell, theme, navigation, localisation (en/hi/mr) | 🚧 In progress | Phase 2 |
| Train and station search, full timetable, offline save | 📋 Planned | Phase 3, needs the reference pack build |
| Live running status | ⛔ Blocked on data | No free authorised source. Code ships with an unavailable state |
| PNR status | ⛔ Blocked on data | No public self-serve API. Offers an official deep link |
| Seat availability, fare | ⛔ Blocked on data | Same |
| Station arrival/departure boards | ⛔ Blocked on data | Same |
| Coach position | ⛔ Blocked on data | Same |
| Notifications and journey reminders | 📋 Planned | Phase 6 |
| Offline mode | 📋 Planned | Phase 7 |

The reason for the blocked rows is documented, with sources and prices, in [`docs/API_SOURCES.md`](docs/API_SOURCES.md) and [`docs/RESEARCH.md`](docs/RESEARCH.md). Short version: Indian Railways data is owned by the Ministry of Railways and operated by CRIS; reuse beyond personal viewing needs permission; the official developer channel (Pravah) requires approval; commercial aggregators start at about ₹699–999/month for 30,000–40,000 requests, and their free tiers are 500 requests a month — enough for development, not for users.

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
