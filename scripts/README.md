# Scripts

## `build_railpack.py`

Builds the offline timetable pack from the open railway dataset.

```bash
python scripts/build_railpack.py \
    --timetable-csv data/raw/timetable.csv \
    --stations-csv data/raw/stations.csv \
    --snapshot-date 2017-11-01 \
    --out build/railpack.sqlite
```

It writes `build/railpack.sqlite` and `build/railpack.manifest.json`. The
manifest carries the snapshot date, row counts, licence, attribution and a
SHA-256 of the pack, and the app displays those values so a user always knows
how old the timetable is.

Behaviour worth knowing:

- **Fails loudly.** A missing required column, an unrecognised column, a
  duplicate stop, or an empty file is a hard error with a message naming the
  file and the line. It never drops a column it does not understand.
- **Never invents a time.** An unreadable arrival stays `NULL` and is reported
  as a warning; it is not replaced with the scheduled time or with midnight.
- **Tolerant of header drift.** `train_no`, `train_number` and `trainno` all map
  to the same field, because the data.gov.in files have changed spelling between
  snapshots.

## Why the pack is not committed

It is tens of megabytes and rebuilt on demand. It is published as a GitHub
Release asset and downloaded by the app. See `docs/ARCHITECTURE.md` §5.
