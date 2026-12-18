# Requirements

Derived from the master project brief. Each requirement has an ID, a module, an acceptance test and a data dependency. **A requirement is only "done" when its acceptance test passes in CI or on a device.**

Status values: `TODO` · `IN PROGRESS` · `DONE` · `BLOCKED-DATA` (code can ship, the data source cannot) · `OUT OF SCOPE`

---

## 1. Functional requirements

### Module A — Home

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| A1 | Home screen shows search entry, PNR entry, live status entry, station entry | Widget test finds all four entry points | none | TODO |
| A2 | Recent searches persist across restarts, max 20, clearable | Unit test on repository; restart preserves order | local | TODO |
| A3 | Favourite trains persist, add/remove from any train screen | Widget + repository test | local | TODO |
| A4 | Nearby stations by location, permission requested only on tap | Device test: denial shows explanation, not a crash | optional GPS | TODO |
| A5 | Language selector changes the UI without restart | Widget test switches en→hi and asserts a translated label | local | TODO |

### Module B — Train search

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| B1 | Search by train number, exact and partial | Query "129" returns matching trains | reference pack | TODO |
| B2 | Search by train name, case-insensitive, partial | Query "rajdhani" returns Rajdhani trains | reference pack | TODO |
| B3 | Search by source and/or destination station | Query "PUNE → BCT" returns trains on that pair | reference pack | TODO |
| B4 | Result card shows name, number, category, source, destination, departure, arrival, running days | Golden test on the card | reference pack | TODO |
| B5 | Empty and error states are distinct and actionable | Widget test for both | none | TODO |

### Module C — Live train status

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| C1 | Show current/last reported station, next station, delay, progress | Provider test against recorded fixture | authorised provider | BLOCKED-DATA |
| C2 | Always show source and timestamp | Golden test asserts the badge is present | — | TODO |
| C3 | Distinguish LIVE / LAST REPORTED / SCHEDULED / ESTIMATED visually | Widget test for each `DataKind` | — | TODO |
| C4 | When no provider is configured, show "not available from an authorised source" + official link, never a position | Widget test asserts no map marker renders | — | TODO |
| C5 | Route map with the train's position only when position is station-based, labelled as such | Manual review of wording | — | BLOCKED-DATA |
| C6 | Client-side caching and rate limiting so we do not burn quota | Unit test: second call within TTL does not hit the network | — | TODO |

### Module D — Timetable

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| D1 | Full route with all intermediate stations, arrival, departure, halt, distance | Query 12951 returns the full stop list in order | reference pack | TODO |
| D2 | Running days shown per stop as applicable | Fixture test | reference pack | TODO |
| D3 | Save a timetable offline | Airplane-mode test reads a saved timetable | local | TODO |
| D4 | Show the snapshot date and source of the timetable on the screen | Golden test asserts the string | — | TODO |

### Module E — PNR

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| E1 | Accept a PNR, validate 10 digits locally before any request | Unit test rejects 9 and 11 digits with no network call | — | TODO |
| E2 | Show booking status, current status, coach, berth, per-passenger status, chart status | Provider test against recorded fixture | authorised provider | BLOCKED-DATA |
| E3 | Never store the PNR: no disk write, no log line, no cache | Test asserts the DB and log are clean after a lookup | — | TODO |
| E4 | When unavailable, offer a deep link to the official IRCTC/NTES channel | Widget test asserts the link | — | TODO |

### Module F — Seat availability

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| F1 | Train + from + to + date + class + quota inputs, validated | Widget test on validation rules | — | TODO |
| F2 | Availability and fare only from a configured authorised provider | Fixture test | authorised provider | BLOCKED-DATA |
| F3 | No availability value is ever displayed without a source and timestamp | Code review + golden test | — | TODO |

### Module G — Station information

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| G1 | Station search by code or name | Query "NDLS" and "New Delhi" both resolve | reference pack | TODO |
| G2 | Arrivals and departures boards with scheduled and expected times, platform when known | Fixture test | authorised provider | BLOCKED-DATA |
| G3 | Unavailable fields are shown as "not available", never as a plausible default | Widget test | — | TODO |

### Module H — Coach position

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| H1 | Engine, general, sleeper, AC, pantry and other coaches in order | Fixture test | authorised provider | BLOCKED-DATA |
| H2 | Only shown when the provider actually returns coach data | Widget test asserts the empty state otherwise | — | TODO |

### Module I — Notifications

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| I1 | Optional notifications for departure, arrival, delay, platform change, favourite status, journey reminders | Device test with permission granted and denied | FCM | TODO |
| I2 | Permission is requested in context, with an explanation, and never at first launch | Manual review | — | TODO |
| I3 | Local reminders work with no network | Airplane-mode device test | local | TODO |
| I4 | No notification is sent for information we do not have | Code review | — | TODO |

### Module J — Offline

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| J1 | Timetables, favourites, recent searches, saved journeys available offline | Airplane-mode test across all four | local | TODO |
| J2 | Last-sync timestamp visible wherever cached data is shown | Golden test | — | TODO |
| J3 | Stale data is visibly marked after a configurable age | Widget test with an old timestamp | — | TODO |

### Module K — Languages

| ID | Requirement | Acceptance test | Data dependency | Status |
|---|---|---|---|---|
| K1 | English, Hindi, Marathi complete | Test asserts no untranslated key in hi/mr | local | TODO |
| K2 | Adding a language requires one ARB file and one registry entry | Documented in CONTRIBUTING, verified by review | — | TODO |
| K3 | Layouts survive longer Hindi/Marathi strings | Golden tests at 320 dp width | — | TODO |

---

## 2. Non-functional requirements

| ID | Requirement | Acceptance test |
|---|---|---|
| N1 | Cold start to usable home screen under 2 s on a mid-range device | Profile-mode measurement recorded in the release notes |
| N2 | App works on Android 8.0 (API 26) and above | CI builds; device smoke test |
| N3 | No secret, key or token in the repository or the APK | `gitleaks` in CI; APK string scan |
| N4 | Every network failure produces a message a non-technical user understands | Widget tests for timeout, offline, 5xx, rate limit |
| N5 | No personal data leaves the device except the minimum needed for a lookup | Data-flow review |
| N6 | Accessibility: minimum 14 sp body text, contrast ≥ 4.5:1, all icons labelled | Manual audit with TalkBack |
| N7 | Free-tier limits respected: the app never exceeds the configured provider quota | Worker quota guard test |
| N8 | All data shown is traceable to a named source with a timestamp | Code review: `DataMeta` is non-optional |

---

## 3. Explicitly out of scope

- Ticket booking, cancellation or payment of any kind.
- Automating IRCTC forms, CAPTCHA, OTP or bank authentication.
- Scraping NTES or any site whose terms forbid it.
- Inventing, interpolating or "smoothing" train positions between stations.
- Storing passenger names, ages or PNRs.
- A web app, iOS app or desktop app (Android first, as briefed).

---

## 4. Definition of done for the project

The project is complete when: the APK builds and installs; train search and timetable work against the licensed reference pack; the live, PNR, availability, board and coach modules either work against an authorised source **or** are documented as blocked with an honest in-app fallback; offline and notifications work; critical tests pass; the repository holds the full source; docs are current; and the APK is downloadable from a GitHub Release.

Until then the app must not be described as a "fully functional railway tracker".
