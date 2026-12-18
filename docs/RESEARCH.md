# Phase 0 — Research and Feasibility

**Project:** RailPath (working title) — Indian Railway live tracking Android app
**Document status:** Draft for owner approval
**Research date:** 19 December 2026
**Researched by:** project team (Android, backend, data integration, security)

---

## 0. Scope decision (19 December 2026)

The owner clarified the project is **for personal use only: one user, no public
release, no commercial use, very few requests.**

That changes the cost answer completely, and this is the decision the rest of the
document is read against:

| Question | Answer now |
|---|---|
| Do we need a paid plan? | **No.** A provider's free tier is enough: 500 requests a month is about 16 lookups a day for one person |
| Which provider? | **RailRadar free plan** — it includes every endpoint on the free tier, PNR included, which RailCore's free plan no longer does |
| What does the app cost? | **₹0.** No paid API, no paid hosting, no paid database |
| Does personal use make NTES scraping acceptable? | **No.** The NTES terms forbid systematic downloading and building a database from the site regardless of who is doing it. A licensed provider is still the only clean route |
| What still needs care? | Spending 500 requests in one evening. The Worker therefore has a monthly ceiling of 450 and a daily ceiling of 15 |

Caching does most of the work: a live status response is cached for 120 seconds,
so refreshing the same screen five times in two minutes costs one request.

---

## 1. The one question this document answers

> Which of the app's features can actually be built, legally and for free, today?

Short answer:

| Feature group | Buildable for free? | Why |
|---|---|---|
| Train search, timetable, station list, route map, offline schedules | **Yes** | Open Government Data (data.gov.in) under the OGD licence, plus OpenStreetMap for geometry |
| Live train running status | **No, not for a public app** | No free, authorised, production-scale source exists. Paid providers start at about ₹699–999/month for 30,000–40,000 requests |
| PNR status | **No** | No public self-serve API from IRCTC or CRIS. Paid resellers only, and the cheapest free tiers are 100–500 lookups/month |
| Seat availability and fare | **No** | Same as PNR |
| Coach position | **No** | Only available through CRIS vendor APIs |
| Station live boards | **No** | Same as live status |
| Notifications, offline storage, Hindi/Marathi, dark mode | **Yes** | All local, no data dependency |

This is the single most important finding, and it drives the whole architecture: **the app is built so that every data feature sits behind a provider interface with a capability flag.** Features whose provider is not configured show an honest "not available" state and a link to the official source — never a fabricated value.

---

## 2. The Indian railway data ecosystem

### 2.1 Who owns the data

Indian Railways data is owned by the Ministry of Railways and operated by the **Centre for Railway Information Systems (CRIS)**, the IT arm that runs NTES (National Train Enquiry System), IRCTC, and the freight systems. Any reuse beyond personal, non-commercial viewing needs their permission.

CRIS is not hostile to developers. Since 15 August 2021 it runs **Pravah**, a WSO2-based API gateway and developer portal, precisely so that third parties can get data through a controlled, authenticated, rate-limited channel instead of scraping the public NTES site. Published figures: 140+ APIs, 600+ resources, about 1.25 million API calls a day, 45+ consumers across B2B and B2C.

So the legitimate path exists. It is a **registration and approval process**, not a sign-up-and-go free tier.

### 2.2 The three ways people get railway data, and what each costs

**Path A — Pravah / CRIS approval (official)**

1. Register on the CRIS API developer portal (Pravah).
2. Accept the Terms of Use.
3. Submit a use case: what the app is, who uses it, expected request volume.
4. CRIS reviews it and may ask for clarifications or an agreement.
5. On approval, you receive a client ID / secret, and the API documentation becomes visible.
6. Subscribe to the APIs you need (NTES live status, PNR, schedule, and so on).

The Terms of Use are strict in ways that matter to us:

- The API must be used **for your own organisation**, not resold or sub-licensed to third parties.
- No reverse engineering, no probing, no circumventing authentication.
- No use where an API failure could cause death, injury or environmental damage.
- Support contact: `apimsupport@cris.org.in`.

Cost: not published as a public price list. **This is an open question for the owner** — approval is not guaranteed, and any commercial terms are unknown until CRIS responds. It is the correct first move regardless, because it is the only route that gives real, authorised live data.

**Path B — NTES public website**

`enquiry.indianrail.gov.in` is free and public, and it has an underlying JSON API. Its terms are explicit:

- You may print or download extracts **for personal use only**.
- You may **not** "create a database in electronic or structured manual form by regularly or systematically downloading and storing" its pages.
- No part may be included "in any public or private electronic retrieval system or service" without prior written permission.
- Railway data "should not be used for commercial purpose".

CRIS does say that material may be reproduced free of charge **after taking proper permission by email**. A permission request is a cheap, concrete action we can take. Until a reply arrives, scraping NTES is out of scope — it would break the project's own rule against bypassing access restrictions, and it is the fastest way to get an app's IP blocked or an owner into a legal argument.

The separate **NTES vendor API** (`TrainService?action=LiveStation`, service 951, documented in CRIS/HUB/APIS-NTES-INFO) is real REST/JSON, but it is issued only to station display-board vendors with a `custID`/`custPass` shared privately by CRIS, and the specification itself is marked confidential and restricted. Not available to an independent app developer.

**Path C — third-party commercial aggregators**

Several companies resell railway data through clean REST APIs. They are all independent and none is affiliated with IRCTC or Indian Railways.

| Provider | Free tier | Cheapest paid | Notes |
|---|---|---|---|
| RailCore | 500 requests/month, 60/minute, 100/day | ₹699/month, 40,000 requests | 31 endpoints incl. live status, PNR, seat availability, coach position. PNR and seat availability were removed from the free plan on 14 Dec 2026 |
| RailRadar | 500 requests/month | ₹999 + 18% GST/month, 30,000 requests | Live positions come from anonymised GPS shared by its own users, validated against route and expected speed. Reservation data is aggregated from third-party public sources and marked not authoritative |
| RapidAPI "IRCTC Unofficial" | 150/month | $2.99/month, 5,000 | Reseller of scraped data; legal standing unclear |
| RapidAPI "TrainJourney IRCTC" | 6/month | $24/month, 30,000 | Same caveat |
| RapidAPI "IRCTC" | 10/month | $9.99/month, 7,000 | Same caveat |

Two conclusions:

1. **Free tiers are development-scale, not user-scale.** 500 requests a month is roughly 16 lookups a day across *all* users. It cannot serve a public app.
2. **The RapidAPI resellers are legally the weakest option** — they are republishing data whose owner restricts redistribution. Building a product on them contradicts the project's own rule 8 and 9 about not bypassing access conditions. They are documented here for completeness, not recommended.

RailRadar's model is nonetheless an important design clue: its live positions come from **GPS shared by its own users**. That is how the category works in practice, and it is a legitimate, owner-controlled route to GPS-level accuracy that does not depend on scraping anyone. It is recorded in the roadmap as an optional future module (see `ROADMAP.md`, Phase 11, and `RISK_REGISTER.md`, R-07 for the consent and privacy work it needs).

### 2.3 What is genuinely free: reference data

The **Open Government Data platform (data.gov.in)** publishes, under the Ministry of Railways:

- **Indian Railways Train Time Table** — train-wise departure and arrival times at each station, route, distance, source and destination. Released under NDSAP; the OGD licence is India's open licence, equivalent to CC BY 4.0 (reuse and redistribution allowed with attribution). Files of 7.7 MB (2015 snapshot) and 16 MB (2017 snapshot) are downloadable, and the catalogue entry advertises APIs.
- **Station catalogue** — station codes, names, coordinates. DataMeet's open spatial repository is the usual source for the 8,990-station coordinate set.

**The catch, stated plainly: the published snapshots are from 2015 and 2017.** Train numbers, timings and even some train names have changed since. This dataset is excellent for structure, licensing and offline behaviour, and unsafe as a statement of today's timetable unless it is refreshed.

How we handle that honestly:

- The app labels all reference data with the **snapshot date and source** on every schedule screen.
- The data pipeline is built so a fresher source can be dropped in without touching the app (see `ARCHITECTURE.md`, section 5).
- Until a fresher authorised source is available, the timetable is presented as "reference schedule, snapshot of <date>" and not as live or guaranteed.

### 2.4 Licences we must respect

| Data | Licence | Obligation |
|---|---|---|
| data.gov.in timetable | OGD License India (≈ CC BY 4.0) | Attribute "Source: data.gov.in, Ministry of Railways"; keep the licence notice |
| DataMeet station coordinates | Open, per-file (verify each file) | Attribution |
| OpenStreetMap tiles and railway geometry | ODbL for data, tile usage policy for tiles | "© OpenStreetMap contributors" on the map; no heavy use of the community tile server |
| Kaggle "Indian Railways — Delay Dataset" (MIT) | MIT for the packaging, scraped provenance for the content | Use for delay modelling experiments only, never as authoritative data |
| NTES / CRIS | Restricted, permission required | Do not redistribute; request permission first |

---

## 3. Free-tier hosting reality check

The backend's job is to keep provider keys off the phone and to cache responses. It needs no database of its own for v1.

| Option | Free allowance | Catch |
|---|---|---|
| **Cloudflare Workers** | 100,000 requests/day, 10 ms CPU per invocation, 128 MB, 50 subrequests/request; static asset requests free and unlimited; KV 100k reads + 1k writes/day | 10 ms CPU is tight for heavy work — fine for a proxy that normalises JSON. Exceeding the daily cap fails requests (error 1027) rather than billing |
| Supabase | 500 MB Postgres, 50,000 MAU, 5 GB egress, 2 active projects | Projects **pause after a week of inactivity** — unsuitable as the only backend for a low-traffic app |
| Render free web service | 750 instance hours/month, 512 MB | **Spins down after 15 minutes** without traffic, about a minute to wake. Free Postgres expires 30 days after creation. Render says not to use free instances for production |

**Decision:** Cloudflare Workers as the primary backend (never sleeps, no card, generous daily cap), with a FastAPI-on-Render variant kept in the repo as the documented fallback if we outgrow it or need long-running jobs. This satisfies the "free-first, no subscription" rule.

Flutter, Riverpod, drift/SQLite, flutter_map and GitHub Actions on a public repository are all free with no meaningful cap for this project.

---

## 4. What this means for the product

The app that can be built today, for free, and sold honestly:

**Strong, fully free:**
- Train and station search over the full network
- Full timetable with intermediate stations, halts, distance, running days
- Offline saved timetables, favourites, recent searches, last-sync timestamps
- Route visualisation on OpenStreetMap
- English, Hindi, Marathi with an architecture for more languages
- Dark/light mode, Material 3
- Journey reminders and local notifications

**Possible on a free tier, for one user:**
- Live running status and PNR status through RailRadar's free plan (500 requests/month, every endpoint included)
- Station boards and seat availability once their response schemas are wired — same free plan, same quota
- Coach position, which RailRadar returns inside its live response as a coach string

The free tier is the whole reason the answer changed: 500 requests a month is
nothing for a public app and plenty for one person who checks a train twice a day.

**Never, under this project's rules:**
- Fabricated live positions or estimated GPS
- Scraped NTES in production
- Storing PNR data we do not need

The difference between this project and the apps it is inspired by is not features on day one — it is that this app tells the user, on screen, exactly what it knows, how fresh it is, and where it came from.

---

## 5. Open questions for the owner

1. **Apply to CRIS Pravah?** This needs your name, an organisation name (a personal project is acceptable to state), and a use-case description. It is free to apply. Recommend: yes, immediately, because approval time is outside our control.
2. **Send a permission request to CRIS/NTES?** Free, one email. Recommend: yes.
3. **If Pravah is refused, do we fund a paid provider?** RailCore Starter is ₹699/month (about ₹8,400/year) for 40,000 requests. That is not enough for a public app but is enough for a pilot with a few dozen users. No purchase will be made without your explicit approval.
4. **Working title.** "RailPath" is a placeholder. Brand name, icon and colour system are a Phase 2 decision and need your sign-off.
5. **Snapshot timetable.** Do you accept shipping the 2015/2017 OGD timetable clearly labelled as a reference snapshot, or do you prefer the timetable module to stay empty until a fresher source exists? Recommend: ship it, labelled.

---

## 6. Sources

- CRIS Pravah API portal — https://gw.crisapis.indianrail.gov.in/ and https://crisapis.indianrail.gov.in/
- Pravah Terms of Use — https://crisapis.indianrail.gov.in/authenticationendpoint/privacy_policy.do
- NTES Terms and Conditions — https://www.enquiry.indianrail.gov.in/mntes/disclaimerDisplay.html
- NTES Live Station API specification (CRIS/HUB/APIS-NTES-INFO, v1.0, 18-Oct-2021) — https://telerb.railnet.gov.in/raw-attachment/wiki/UpLoads/API_based_NTES-IPIS_Integration.pdf
- WSO2 case study on Pravah — https://wso2.com/customers/cris-revolutionizes-indian-railways-wso2/
- data.gov.in, Indian Railways Train Time Table — https://www.data.gov.in/catalog/indian-railways-train-time-table
- RailCore developer docs and changelog — https://railcore.tech/developers/irctc-api , https://railcore.tech/docs/changelog
- RailRadar API docs — https://railradar.in/docs
- RapidAPI IRCTC listings — https://rapidapi.com/ (multiple providers)
- Cloudflare Workers limits and pricing — https://developers.cloudflare.com/workers/platform/limits/
- Render free tier — https://render.com/docs/free
- Supabase free tier (pausing behaviour) — https://supabase.com/pricing
- OpenStreetMap tile usage policy — https://operations.osmfoundation.org/policies/tiles/
