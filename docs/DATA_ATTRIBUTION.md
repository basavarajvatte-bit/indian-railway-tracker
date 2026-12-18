# Data Attribution and Licences

This file is the single source of truth for what we use, under what licence, and what we must say about it. The text in section 3 is rendered verbatim in the app's About screen and in the README.

---

## 1. What we use

| Data | Provider | Licence | Obligation | Where it lives |
|---|---|---|---|---|
| Train timetables (train-wise arrival/departure at each station, route, distance, source, destination) | Open Government Data Platform India (data.gov.in), Ministry of Railways, under NDSAP | OGD License India, equivalent to CC BY 4.0 | Attribution; keep the licence notice; do not imply government endorsement | `railpack.sqlite`, built by `scripts/build_railpack.py` |
| Station catalogue with coordinates (~8,990 stations) | DataMeet open spatial repository | Open; check each file's header | Attribution | `railpack.sqlite` |
| Map tiles and railway line geometry | OpenStreetMap contributors | ODbL (data); tile usage policy (tiles) | "© OpenStreetMap contributors" visible on the map; share-alike on derived databases; no heavy use of the community tile server | `flutter_map` at runtime |
| Live status, PNR, availability, boards, coach position | A configured provider (RailCore / RailRadar / CRIS Pravah) | Provider's own terms | Named on screen next to the data, with a timestamp | Worker responses, never persisted |
| Historical delay data (research only) | Kaggle, "Indian Railways — Delay Dataset" | MIT for the packaging; scraped provenance for the content | Use for offline statistics only, never as current status | Not shipped in the app |

---

## 2. What we must not do

- Redistribute NTES or IRCTC data, in any form, in a published asset.
- Present the OGD timetable as a current, guaranteed schedule.
- Remove the OpenStreetMap attribution.
- Ship a derived OSM database without the share-alike terms.
- Re-publish a provider's live data as our own dataset.

---

## 3. Attribution text (verbatim, shown in the app and the README)

```
RailPath is an independent project. It is not affiliated with, endorsed by or
supported by Indian Railways, CRIS, NTES or IRCTC.

Timetable and station reference data: Open Government Data Platform India
(data.gov.in), Ministry of Railways, released under the National Data Sharing
and Accessibility Policy (OGD License India).

Station coordinates: DataMeet.

Maps: © OpenStreetMap contributors, available under the Open Database Licence.

Live and reservation data, when a provider is configured: <provider name>,
shown with its source and timestamp on every screen that displays it.

Always confirm critical travel information with the official Indian Railways
channels: NTES at enquiry.indianrail.gov.in or the national enquiry number 139.
```

The provider name is substituted at runtime from the `/v1/sources` response. If no provider is configured, that line is omitted entirely rather than left as a placeholder.

---

## 4. How attribution is enforced

- `DataMeta.source` is a required field on every data object; a test asserts it is non-empty.
- The provenance badge is a required widget in every screen that shows railway data; a golden test fails if it is missing.
- The railpack manifest carries `licence` and `attribution` strings, and the build script refuses to produce a pack without them.
- `docs/DATA_ATTRIBUTION.md` is reviewed in the Phase 9 QA pass and before every release.
