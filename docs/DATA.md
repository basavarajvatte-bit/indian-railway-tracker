# Station data

The app ships a station list inside itself, so station search works with no
internet and no API key.

| | |
|---|---|
| File | `assets/data/stations.json` |
| Source | DataMeet railways dataset, https://github.com/datameet/railways |
| Licence | CC0 (public domain dedication), as stated in that repository |
| Stations | 8,989 |
| Built by | `scripts/build_stations.py` |
| Rebuild | `python scripts/build_stations.py <stations.geojson> assets/data/stations.json` |

## What is in the file

Each station has: code, name, city, state, zone and a popularity number.

`p` (popularity) is **not** passenger data. It is a guess from the station name:
junctions and central/terminus stations score higher, plus a short hand-written
list of the biggest stations. It is used only to order search results, and the
About screen says so.

## What is not in the file

- **Hindi and Marathi station names.** The source dataset does not carry them, and
  this project will not machine-translate names silently, so those fields are
  absent rather than wrong. A Hindi search will not match yet.
- Coordinates. The picker does not use a map, so they were left out to keep the
  file smaller.

## Known gaps in the source data

- Some well-known names are missing: LKO is listed as "Lucknow", not "Lucknow
  Charbagh", so searching "Charbagh" finds nothing.
- Stations whose name does not contain their city (Shivajinagar, Khadki,
  Hadapsar for Pune) are reachable by name or code, and the biggest cities also
  have an explicit extra-station list in `lib/core/stations/station_directory.dart`.

## Spelling and old names

`spellingAliases` in `station_directory.dart` maps what people type to the
official city: lakhnau, puna, bombay, madras, calcutta, bangalore, banaras,
allahabad, osmanabad and a few more. Each one was checked against the dataset.
