# API Sources — Access, Licence, Limits, Status

Last reviewed: **19 December 2026**. Every row was checked against the provider's own documentation or terms page on that date. Free tiers change without notice; re-verify before relying on any number here.

Status legend: `AVAILABLE` (usable today) · `APPLY` (needs approval/registration) · `PAID` (costs money) · `BLOCKED` (terms forbid it) · `PLANNED` (built but not wired)

**Chosen for this project (personal use, free tier only): S6 RailRadar free plan.**
500 requests/month, every endpoint included, no card. The Worker enforces 450/month
and 15/day so the quota is never spent by accident. S5 RailCore free is the
fallback if RailRadar's free tier changes: it still covers live status and
schedules, but not PNR or seat availability.

---

## 1. Master table

| # | Source | Covers | Access | Licence / terms | Rate limits | Cost | Status |
|---|---|---|---|---|---|---|---|
| S1 | **CRIS Pravah** (official API gateway) | NTES live status, PNR, schedule, station boards, coach position | Register → submit use case → CRIS approval → client ID/secret → subscribe | Terms of Use: own-organisation use only, no sub-licensing, no reverse engineering, no circumvention | Set per subscription by CRIS | Not published; approval may carry terms | `APPLY` |
| S2 | **NTES public site** | Live status, station boards, PNR | Web only, no documented public API | Personal use only; no systematic database building; no commercial use; written permission needed for any redistribution | Undocumented | Free | `BLOCKED` |
| S3 | **NTES vendor API** (LiveStation 951, IPIS) | Station arrival/departure boards | `custID`/`custPass` issued privately by CRIS to station vendors | Specification marked confidential and restricted | Designed for 3-minute polling by station display software | Not offered to app developers | `BLOCKED` |
| S4 | **IRCTC** | PNR, availability, booking | No public self-serve API for independent developers | Booking automation explicitly prohibited | — | — | `BLOCKED` |
| S5 | **RailCore** | 31 endpoints: stations, trains, schedules, routes, coach position, live status, trains between stations, PNR, seat availability, fares | Self-serve API key | Independent, not affiliated with IRCTC/Indian Railways; read-only | Free: 500/month, 60/min, 100/day. Starter: 40,000/month, 120/min | Free tier; ₹699/month Starter | `PLANNED` (fallback) |
| S6 | **RailRadar** | 28 endpoints: live status, schedules, trains between stations, delay report, route geometry, coach layout, PNR, availability, fare, station boards, lookup | Self-serve API key, `Authorization: Bearer` | Independent, not affiliated; live positions are anonymised GPS from its own users; reservation data aggregated from third parties and marked not authoritative | Free: 500/month, every endpoint included | Free tier; ₹999 + 18% GST/month Developer (30,000 req) | **`AVAILABLE` — chosen** |
| S7 | **data.gov.in — Indian Railways Train Time Table** | Train-wise arrival/departure at each station, route, distance, source, destination | Direct download; catalogue also advertises APIs | NDSAP; OGD License India (≈ CC BY 4.0), attribution required | None for file download | Free | `AVAILABLE` |
| S8 | **DataMeet station catalogue** | ~8,990 station codes with coordinates | Download from the repository | Open; verify per file | None | Free | `AVAILABLE` |
| S9 | **OpenStreetMap** | Railway line geometry, station nodes, base map | Tiles + data download | Data: ODbL (attribution + share-alike on derived databases). Tiles: usage policy, no heavy use of the community server | Community tile server: for light/dev use only | Free | `AVAILABLE` |
| S10 | **Kaggle — Indian Railways Delay Dataset** | 8,992 trains, 172,112 schedule rows, one year of station-level delays | Download | MIT packaging; content was scraped | None | Free | `AVAILABLE` (research only) |
| S11 | **RapidAPI IRCTC resellers** | Live status, PNR | Self-serve key | Resold scraped data; legal standing unclear | e.g. 150/month free, 5,000/month at $2.99 | $2.99–$24/month | `BLOCKED` by project rule 8 |

---

## 2. What each row means for the build

### S1 — CRIS Pravah (the only route to real live data)

This is the correct first action. It is free to apply and it is the only source that would give authorised live running status, PNR and coach position without scraping.

What we send:

- Applicant: Basavaraj Vatte (individual developer)
- Purpose: a free Android app giving passengers train search, timetable, offline schedules and — if APIs are granted — live running status, station boards and PNR status
- Expected volume: to be stated honestly as low at first (a pilot, a few hundred requests/day), growing with users
- Contact: the owner's email

What we must accept: no sub-licensing, no reverse engineering, no use in safety-critical contexts, usage limited to our own app.

**Where to write:** register at the Pravah developer portal; support address `apimsupport@cris.org.in`.

**Fallback if refused:** the live modules stay `PLANNED`, the app shows "not available from an authorised source" and offers a deep link to NTES / the official app.

### S2 / S3 / S4 — NTES, vendor API, IRCTC (not usable)

Recorded here so nobody re-opens the question. Scraping NTES breaks rule 8 ("never display fake live train locations" is the spirit; the letter is "do not bypass authentication, CAPTCHAs, rate limits or access restrictions"). The vendor API needs credentials CRIS will not issue to an app. IRCTC has no public API and prohibits automation.

There is one cheap, legitimate action: **send a permission request to CRIS** describing the project and asking what is permitted. CRIS's own site says material may be reproduced free of charge after proper permission by email. Until a reply arrives, the answer is no.

### S5 / S6 — RailCore and RailRadar (development and pilot only)

Both are honest, well-documented, self-serve APIs and both are usable **today** with a free key. Neither can carry a public app:

- 500 requests/month ≈ 16 lookups per day for the entire user base.
- Free plans exclude exactly the features users care most about (RailCore removed PNR and availability from Free on 14 Dec 2026).
- Paid plans start at ₹699–999/month and cap at 30,000–40,000 requests — roughly 1,000 requests/day, which is a pilot, not a product.

**Decision:** RailRadar free, because it is the only free tier that still includes
PNR and availability. The adapter is implemented in `backend/worker/src/providers.ts`
using only field names published in its response schemas:

- `GET /v1/trains/{number}/live` → `data.currentLocation.stationCode`, `data.nextHalt.stationCode`, `data.delayMinutes`, `data.isLive`, `data.lastUpdatedAt`, `data.train.distance`, `data.currentLocation.distanceFromOriginKm`
- `GET /v1/pnr/{pnr}` → `data.pnrNumber`, `data.train.number`, `data.charting.isPrepared`, `data.passengers[].bookingStatus` / `currentStatus` / `coach` / `berthNumber` / `berthCode`

Two rules taken straight from their documentation:

1. `isLive: false` means the answer came from a timetable. The Worker labels that
   response `SCHEDULED`, not `LIVE`.
2. Live positions are GPS shared by RailRadar's own users, so the source string
   always says RailRadar. It is never described as Indian Railways data.

The station board (`GET /v1/stations/{code}/live`) is **not** implemented: its
response schema is not on the public page, and guessing field names would produce
a silently empty board. It returns a clear `adapter_not_implemented` error until the
schema is confirmed.

The key lives only in the Worker (`wrangler secret put PROVIDER_KEY`). It is never
in the app, never in this repository.

### S7 / S8 — the free reference dataset

This is the backbone of the free product. Fields available in the timetable file: train number, train name, serial number, station code, station name, plus arrival, departure, distance and running days in the fuller variants. Station coordinates come from DataMeet.

Two hard caveats to carry into the UI:

1. **Snapshot age.** The published files are the 2015 and 2017 timetables. The app must show the snapshot date next to every schedule.
2. **Schema drift.** The 2015 file (7.7 MB) and 2017 file (16 MB) are not guaranteed to have identical columns. The import pipeline therefore validates columns and fails loudly instead of silently importing garbage.

### S9 — OpenStreetMap

Used for two things: the base map in the route view, and railway line geometry for drawing the route. Attribution "© OpenStreetMap contributors" is required on the map. The community tile server must not be used as a production CDN for a released app — Phase 2 picks either a free-tier tile provider or a self-hosted style.

### S10 — delay dataset

Interesting, not authoritative, and scraped in origin. Its only legitimate use is offline research: for example, estimating a realistic "on-time probability" per train from historical delays, which we would then present as a historical statistic, clearly labelled, and never as current status.

---

## 3. Attribution text the app must display

```
Timetable and station reference data: Open Government Data Platform India
(data.gov.in), Ministry of Railways — OGD License India.
Station coordinates: DataMeet.
Maps: © OpenStreetMap contributors (ODbL).
Live and reservation data: <provider name>, when configured.
RailPath is not affiliated with Indian Railways, CRIS or IRCTC.
```

This text lives in `docs/DATA_ATTRIBUTION.md` and is shown in the app's About screen.

---

## 4. Re-verification checklist (run before every release)

- [ ] Pravah application status checked
- [ ] Provider free-tier limits re-read on the provider's pricing page (they changed twice in 2026)
- [ ] data.gov.in catalogue checked for a newer timetable snapshot
- [ ] OpenStreetMap tile policy re-read if the map provider changes
- [ ] No key, token or credential present in the repository (`git grep` + CI secret scan)


---

## S12 — IRCTC online charts (narrow exception, read-only)

| | |
|---|---|
| Covers | Train composition, coach composition, vacant berths, train schedule |
| Access | Direct HTTPS from the user's phone, or an in-app WebView where the user signs in themselves |
| Terms | IRCTC's terms forbid automated access. The owner accepted this risk for this one feature; see the exception in `CONTRIBUTING.md` and R-17 in the risk register |
| Limits in code | Allowlisted paths only, user-initiated, 30 requests/minute, 2 s gap, one retry, 10-minute cache, no captcha or login automation |
| Status | `UNVERIFIED` — whether IRCTC answers a phone without a login is not yet known. Phase 0 decides |

If Phase 0 fails, this row stays here marked unverified and the module stays
hidden. No sample data will be presented as a real chart.


---

## S13 — IRCTC online-charts API (verified shapes, 20 Dec 2026)

Read-only, from the phone, through the official page in a WebView. Shapes as
observed, field names only:

| Call | Body | Response fields seen |
|---|---|---|
| `POST /online-charts/api/trainComposition` | trainNo, jDate, boardingStation | cdd[] (coachName, classCode, positionFromEngine, vacantBerths), chartStatusResponseDto (chartOneFlag, chartTwoFlag, remoteStationCode, chartStatus), trainStartDate, chartOneDate, chartTwoDate, remote, nextRemote, avlRemoteForBooking |
| `POST /online-charts/api/coachComposition` | trainNo, boardingStation, remoteStation, trainSourceStation, jDate, coach, cls | bdd[], coachName |
| `POST /online-charts/api/vacantBerth` | trainNo, boardingStation, remoteStation, trainSourceStation, jDate, cls, chartType | not captured yet |

`jDate` is the train's **origin** date. `remoteStation` must be the
`remoteStationCode` from the composition response; it is never the boarding
station.
