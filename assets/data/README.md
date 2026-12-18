# Data assets

The offline timetable pack is **not** committed to this repository (it is tens of
megabytes and is rebuilt by CI). It is published as a GitHub Release asset named
`railpack-<version>.sqlite`, together with `manifest.json` describing the snapshot
date, row counts, licence and file hashes.

Build it locally with:

```bash
python scripts/build_railpack.py \
  --timetable-csv data/raw/timetable.csv \
  --stations-csv data/raw/stations.csv \
  --out build/railpack.sqlite
```

See `docs/ARCHITECTURE.md` §5 and `docs/DATA_ATTRIBUTION.md`.
