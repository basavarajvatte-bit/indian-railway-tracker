#!/usr/bin/env python3
"""Build the offline timetable pack (railpack.sqlite) from open railway data.

Input is the Indian Railways train time table published on data.gov.in
(Ministry of Railways, OGD License India) plus an optional station catalogue with
coordinates (DataMeet). Output is a single SQLite file the app can ship or
download, and a manifest describing exactly what is inside it.

Design rules:
  * Validate loudly. A pack with a silently wrong column is worse than no pack.
  * Never invent a value. A missing arrival time stays NULL.
  * Record provenance. The manifest carries the snapshot date, licence and row
    counts, and the app displays them.

Usage:
  python scripts/build_railpack.py \
      --timetable-csv data/raw/timetable.csv \
      --stations-csv data/raw/stations.csv \
      --snapshot-date 2017-11-01 \
      --out build/railpack.sqlite
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import sqlite3
import sys
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path

PACK_SCHEMA_VERSION = 1

# Accepted header spellings, mapped to our canonical names. data.gov.in files
# have changed column names between snapshots, so the importer tolerates the
# known variants and fails on anything unknown.
TIMETABLE_ALIASES = {
    "train_no": "train_no",
    "train_number": "train_no",
    "trainno": "train_no",
    "train_name": "train_name",
    "trainname": "train_name",
    "station_code": "station_code",
    "stationcode": "station_code",
    "station_name": "station_name",
    "stationname": "station_name",
    "arrival_time": "arrival_time",
    "arrival": "arrival_time",
    "arrivaltime": "arrival_time",
    "departure_time": "departure_time",
    "departure": "departure_time",
    "departuretime": "departure_time",
    "distance": "distance_km",
    "distance_km": "distance_km",
    "distance_from_source": "distance_km",
    "halt": "halt_minutes",
    "halt_time": "halt_minutes",
    "halt_minutes": "halt_minutes",
    "sl_no": "sl_no",
    "slno": "sl_no",
    "serial_no": "sl_no",
    "stop_no": "sl_no",
    "day": "day",
    "day_count": "day",
    "running_days": "running_days",
}

STATIONS_ALIASES = {
    "station_code": "station_code",
    "stationcode": "station_code",
    "code": "station_code",
    "station_name": "station_name",
    "stationname": "station_name",
    "name": "station_name",
    "latitude": "latitude",
    "lat": "latitude",
    "longitude": "longitude",
    "lon": "longitude",
    "lng": "longitude",
}

REQUIRED_TIMETABLE = ("train_no", "train_name", "station_code")
REQUIRED_STATIONS = ("station_code", "station_name")


class PackError(Exception):
    """A problem with the input data. Always fatal, always explained."""


@dataclass
class Report:
    warnings: list[str] = field(default_factory=list)
    trains: int = 0
    stops: int = 0
    stations: int = 0
    unmatched_stations: set[str] = field(default_factory=set)


def normalise_header(name: str) -> str:
    """'Train No.' -> 'train_no'. Collapses separators and trims the edges."""
    text = name.strip().lower()
    for separator in (" ", ".", "-", "/", "(", ")", "#"):
        text = text.replace(separator, "_")
    while "__" in text:
        text = text.replace("__", "_")
    return text.strip("_")


def map_headers(headers: list[str], aliases: dict[str, str], required: tuple[str, ...],
                what: str) -> dict[str, str]:
    """Return canonical_name -> original_header."""
    mapping: dict[str, str] = {}
    unknown: list[str] = []
    for header in headers:
        canonical = aliases.get(normalise_header(header))
        if canonical is None:
            if header.strip():
                unknown.append(header)
            continue
        if canonical in mapping:
            raise PackError(
                f"{what}: two columns map to '{canonical}' "
                f"('{mapping[canonical]}' and '{header}'). Fix the source file."
            )
        mapping[canonical] = header

    missing = [name for name in required if name not in mapping]
    if missing:
        raise PackError(
            f"{what}: required column(s) missing: {', '.join(missing)}. "
            f"Found headers: {', '.join(headers)}. "
            f"Known aliases: {', '.join(sorted(set(aliases)))}."
        )
    if unknown:
        raise PackError(
            f"{what}: unrecognised column(s): {', '.join(unknown)}. "
            "Add them to the alias map in scripts/build_railpack.py so the "
            "importer can prove it understands them, instead of dropping data."
        )
    return mapping


def read_rows(path: Path, aliases: dict[str, str], required: tuple[str, ...],
              what: str) -> tuple[list[dict[str, str]], dict[str, str]]:
    if not path.exists():
        raise PackError(f"{what}: file not found: {path}")
    with path.open("r", encoding="utf-8-sig", newline="") as handle:
        sample = handle.read(4096)
        handle.seek(0)
        try:
            dialect = csv.Sniffer().sniff(sample, delimiters=",;\t|")
        except csv.Error:
            dialect = csv.excel
        reader = csv.DictReader(handle, dialect=dialect)
        if not reader.fieldnames:
            raise PackError(f"{what}: file has no header row: {path}")
        mapping = map_headers(list(reader.fieldnames), aliases, required, what)
        rows: list[dict[str, str]] = []
        for raw in reader:
            row = {}
            for canonical, header in mapping.items():
                row[canonical] = (raw.get(header) or "").strip()
            rows.append(row)
    if not rows:
        raise PackError(f"{what}: file has a header but no data rows: {path}")
    return rows, mapping


def clean_time(value: str) -> str | None:
    """Normalise 'HH:MM' / 'H:MM' / 'HHMM' to 'HH:MM'. Anything else is None."""
    if not value:
        return None
    text = value.strip().replace(".", ":")
    if ":" in text:
        parts = text.split(":")
        if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
            hour, minute = int(parts[0]), int(parts[1])
            if 0 <= hour <= 23 and 0 <= minute <= 59:
                return f"{hour:02d}:{minute:02d}"
        return None
    if text.isdigit() and len(text) in (3, 4):
        text = text.zfill(4)
        hour, minute = int(text[:2]), int(text[2:])
        if 0 <= hour <= 23 and 0 <= minute <= 59:
            return f"{hour:02d}:{minute:02d}"
    return None


def clean_int(value: str) -> int | None:
    if not value:
        return None
    digits = "".join(ch for ch in value if ch.isdigit())
    return int(digits) if digits else None


def build(timetable_csv: Path, stations_csv: Path | None, out: Path,
          snapshot_date: str, licence: str, attribution: str,
          source_url: str) -> Report:
    report = Report()

    timetable_rows, _ = read_rows(
        timetable_csv, TIMETABLE_ALIASES, REQUIRED_TIMETABLE, "timetable")
    station_rows: list[dict[str, str]] = []
    if stations_csv is not None:
        station_rows, _ = read_rows(
            stations_csv, STATIONS_ALIASES, REQUIRED_STATIONS, "stations")

    # --- validate timetable -------------------------------------------------
    trains: dict[str, dict[str, object]] = {}
    stops: list[tuple] = []
    seen_stop_keys: set[tuple[str, int]] = set()

    for index, row in enumerate(timetable_rows, start=2):
        train_no = row["train_no"]
        if not train_no:
            raise PackError(f"timetable line {index}: empty train number")
        if not (train_no.isdigit() and 3 <= len(train_no) <= 5):
            report.warnings.append(
                f"timetable line {index}: unusual train number '{train_no}'")

        station_code = row["station_code"].upper()
        if not station_code:
            raise PackError(f"timetable line {index}: empty station code")
        if not (2 <= len(station_code) <= 5):
            report.warnings.append(
                f"timetable line {index}: unusual station code '{station_code}'")

        sl_no = clean_int(row.get("sl_no", ""))
        if sl_no is None:
            sl_no = sum(1 for s in stops if s[1] == train_no) + 1
        key = (train_no, sl_no)
        if key in seen_stop_keys:
            raise PackError(
                f"timetable line {index}: duplicate stop {sl_no} for train {train_no}")
        seen_stop_keys.add(key)

        arrival = clean_time(row.get("arrival_time", ""))
        departure = clean_time(row.get("departure_time", ""))
        if row.get("arrival_time") and arrival is None:
            report.warnings.append(
                f"timetable line {index}: unreadable arrival "
                f"'{row['arrival_time']}' kept as NULL")
        if row.get("departure_time") and departure is None:
            report.warnings.append(
                f"timetable line {index}: unreadable departure "
                f"'{row['departure_time']}' kept as NULL")

        distance = clean_int(row.get("distance_km", ""))
        halt = clean_int(row.get("halt_minutes", ""))
        day = clean_int(row.get("day", "")) or 1

        stops.append((
            train_no, sl_no, station_code,
            row.get("station_name") or None,
            arrival, departure, distance, halt, day,
            row.get("running_days") or None,
        ))

        if train_no not in trains:
            trains[train_no] = {
                "train_no": train_no,
                "train_name": row["train_name"] or f"Train {train_no}",
                "running_days": row.get("running_days") or None,
            }

    if not stops:
        raise PackError("timetable: no usable stops after validation")

    # --- write the pack -----------------------------------------------------
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()

    connection = sqlite3.connect(out)
    try:
        connection.executescript(
            """
            PRAGMA journal_mode = OFF;
            PRAGMA synchronous = OFF;

            CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);

            CREATE TABLE trains (
                train_no      TEXT PRIMARY KEY,
                train_name    TEXT NOT NULL,
                running_days  TEXT,
                train_type    TEXT
            );

            CREATE TABLE stations (
                station_code TEXT PRIMARY KEY,
                station_name TEXT NOT NULL,
                latitude     REAL,
                longitude    REAL
            );

            CREATE TABLE stops (
                train_no     TEXT NOT NULL,
                sl_no        INTEGER NOT NULL,
                station_code TEXT NOT NULL,
                station_name TEXT,
                arrival      TEXT,
                departure    TEXT,
                distance_km  INTEGER,
                halt_minutes INTEGER,
                day          INTEGER,
                running_days TEXT,
                PRIMARY KEY (train_no, sl_no)
            );

            CREATE INDEX idx_stops_station ON stops (station_code, departure);
            CREATE INDEX idx_stops_train ON stops (train_no, sl_no);
            CREATE INDEX idx_trains_name ON trains (train_name);
            """
        )

        connection.executemany(
            "INSERT OR REPLACE INTO trains (train_no, train_name, running_days,"
            " train_type) VALUES (?, ?, ?, NULL)",
            [(t["train_no"], t["train_name"], t["running_days"]) for t in trains.values()],
        )
        connection.executemany(
            "INSERT INTO stops (train_no, sl_no, station_code, station_name, arrival,"
            " departure, distance_km, halt_minutes, day, running_days)"
            " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            stops,
        )

        for row in station_rows:
            code = row["station_code"].upper()
            lat = row.get("latitude") or ""
            lon = row.get("longitude") or ""
            try:
                lat_value = float(lat) if lat else None
                lon_value = float(lon) if lon else None
            except ValueError:
                lat_value = lon_value = None
                report.warnings.append(
                    f"stations: unreadable coordinates for {code}, kept as NULL")
            connection.execute(
                "INSERT OR REPLACE INTO stations"
                " (station_code, station_name, latitude, longitude) VALUES (?, ?, ?, ?)",
                (code, row["station_name"], lat_value, lon_value),
            )

        known = {r[0] for r in connection.execute("SELECT station_code FROM stations")}
        report.unmatched_stations = {
            s[2] for s in stops if s[2] not in known
        }

        generated_at = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
        meta_values = {
            "schema_version": str(PACK_SCHEMA_VERSION),
            "snapshot_date": snapshot_date,
            "generated_at": generated_at,
            "licence": licence,
            "attribution": attribution,
            "source_url": source_url,
            "row_trains": str(len(trains)),
            "row_stops": str(len(stops)),
            "row_stations": str(len(station_rows)),
        }
        connection.executemany(
            "INSERT OR REPLACE INTO meta (key, value) VALUES (?, ?)",
            sorted(meta_values.items()),
        )
        connection.commit()
        connection.execute("VACUUM")
        connection.commit()

        report.trains = len(trains)
        report.stops = len(stops)
        report.stations = len(station_rows)
    finally:
        connection.close()

    # --- manifest -----------------------------------------------------------
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    manifest = {
        "schemaVersion": PACK_SCHEMA_VERSION,
        "snapshotDate": snapshot_date,
        "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "file": out.name,
        "bytes": out.stat().st_size,
        "sha256": digest,
        "counts": {
            "trains": report.trains,
            "stops": report.stops,
            "stations": report.stations,
        },
        "licence": licence,
        "attribution": attribution,
        "sourceUrl": source_url,
        "warnings": report.warnings[:100],
    }
    out.with_suffix(".manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timetable-csv", required=True, type=Path)
    parser.add_argument("--stations-csv", type=Path, default=None)
    parser.add_argument("--out", type=Path, default=Path("build/railpack.sqlite"))
    parser.add_argument("--snapshot-date", default="unknown",
                        help="Date the source data was published, shown in the app")
    parser.add_argument(
        "--licence",
        default="OGD License India (data.gov.in, Ministry of Railways)",
    )
    parser.add_argument(
        "--attribution",
        default="Timetable and station data: data.gov.in, Ministry of Railways.",
    )
    parser.add_argument(
        "--source-url",
        default="https://www.data.gov.in/catalog/indian-railways-train-time-table",
    )
    args = parser.parse_args()

    try:
        report = build(
            timetable_csv=args.timetable_csv,
            stations_csv=args.stations_csv,
            out=args.out,
            snapshot_date=args.snapshot_date,
            licence=args.licence,
            attribution=args.attribution,
            source_url=args.source_url,
        )
    except PackError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2

    print(f"pack written: {args.out}")
    print(f"  trains:   {report.trains}")
    print(f"  stops:    {report.stops}")
    print(f"  stations: {report.stations}")
    if report.unmatched_stations:
        print(f"  stations in timetable but not in the station catalogue: "
              f"{len(report.unmatched_stations)}")
    if report.warnings:
        print(f"  warnings: {len(report.warnings)} (first 10 shown)")
        for warning in report.warnings[:10]:
            print(f"    - {warning}")
    print(f"  manifest: {args.out.with_suffix('.manifest.json')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
