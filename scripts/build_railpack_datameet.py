#!/usr/bin/env python3
"""Build railpack.sqlite from the DataMeet railways dataset.

Inputs:  trains.json (5k trains) and schedules.json (stop-by-stop times).
Output:  a SQLite pack with the same tables the app already reads.

Ordering: the schedules file has no explicit stop number, so stops are ordered by
their `id`, which is the order they appear in the source. The script checks that
against a known train and prints what it found, so a wrong assumption is visible
rather than silent.

Usage:
  python scripts/build_railpack_datameet.py trains.json schedules.json out.sqlite
"""
from __future__ import annotations

import json
import sqlite3
import sys
from datetime import date
from pathlib import Path

SOURCE = "https://github.com/datameet/railways"
LICENCE = "CC0 — DataMeet railways dataset (community-maintained)"


def clean_time(value: str | None) -> str | None:
    if not value or value == "None":
        return None
    text = value.strip()
    if len(text) >= 5 and text[2] == ":":
        return text[:5]
    return None


def main(argv: list[str]) -> int:
    if len(argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    trains_path, sched_path, out_path = Path(argv[1]), Path(argv[2]), Path(argv[3])

    trains_doc = json.loads(trains_path.read_text(encoding="utf-8"))
    schedules = json.loads(sched_path.read_text(encoding="utf-8"))

    trains: dict[str, dict] = {}
    for feature in trains_doc.get("features", []):
        p = feature.get("properties", {}) or {}
        number = str(p.get("number") or "").strip()
        if not number:
            continue
        trains[number] = {
            "number": number,
            "name": (p.get("name") or "").strip(),
            "from_code": (p.get("from_station_code") or "").strip().upper(),
            "to_code": (p.get("to_station_code") or "").strip().upper(),
            "departure": clean_time(p.get("departure")),
            "arrival": clean_time(p.get("arrival")),
            "distance_km": p.get("distance"),
            "duration_m": p.get("duration_m") or p.get("duration"),
            "type": (p.get("type") or "").strip() or None,
            "zone": (p.get("zone") or "").strip() or None,
        }

    by_train: dict[str, list[dict]] = {}
    for row in schedules:
        number = str(row.get("train_number") or "").strip()
        if number not in trains:
            continue
        by_train.setdefault(number, []).append(row)

    for rows in by_train.values():
        rows.sort(key=lambda r: (r.get("id") or 0))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    if out_path.exists():
        out_path.unlink()
    db = sqlite3.connect(out_path)
    db.executescript(
        """
        PRAGMA journal_mode = OFF;
        PRAGMA synchronous = OFF;
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE trains (
            train_no TEXT PRIMARY KEY, train_name TEXT NOT NULL,
            from_code TEXT, to_code TEXT, departure TEXT, arrival TEXT,
            distance_km INTEGER, duration_m INTEGER, train_type TEXT, zone TEXT,
            running_days TEXT
        );
        CREATE TABLE stations (
            station_code TEXT PRIMARY KEY, station_name TEXT NOT NULL,
            latitude REAL, longitude REAL
        );
        CREATE TABLE stops (
            train_no TEXT NOT NULL, sl_no INTEGER NOT NULL,
            station_code TEXT NOT NULL, station_name TEXT,
            arrival TEXT, departure TEXT, distance_km INTEGER,
            halt_minutes INTEGER, day INTEGER, running_days TEXT,
            PRIMARY KEY (train_no, sl_no)
        );
        CREATE INDEX idx_stops_station ON stops (station_code, departure);
        CREATE INDEX idx_stops_train ON stops (train_no, sl_no);
        CREATE INDEX idx_trains_name ON trains (train_name);
        """
    )

    db.executemany(
        "INSERT OR REPLACE INTO trains (train_no, train_name, from_code, to_code,"
        " departure, arrival, distance_km, duration_m, train_type, zone)"
        " VALUES (?,?,?,?,?,?,?,?,?,?)",
        [
            (
                t["number"], t["name"] or f"Train {t['number']}", t["from_code"],
                t["to_code"], t["departure"], t["arrival"], t["distance_km"],
                t["duration_m"], t["type"], t["zone"],
            )
            for t in trains.values()
        ],
    )

    stop_rows = []
    station_names: dict[str, str] = {}
    for number, rows in by_train.items():
        for index, row in enumerate(rows, start=1):
            code = (row.get("station_code") or "").strip().upper()
            if not code:
                continue
            name = (row.get("station_name") or "").strip()
            station_names.setdefault(code, name)
            stop_rows.append((
                number, index, code, name,
                clean_time(row.get("arrival")), clean_time(row.get("departure")),
                None, None, row.get("day") or 1, None,
            ))

    db.executemany(
        "INSERT OR REPLACE INTO stops (train_no, sl_no, station_code, station_name,"
        " arrival, departure, distance_km, halt_minutes, day, running_days)"
        " VALUES (?,?,?,?,?,?,?,?,?,?)",
        stop_rows,
    )
    db.executemany(
        "INSERT OR REPLACE INTO stations (station_code, station_name) VALUES (?,?)",
        sorted(station_names.items()),
    )

    meta = {
        "schema_version": "1",
        "snapshot_date": date.today().isoformat(),
        "generated_at": date.today().isoformat(),
        "licence": LICENCE,
        "attribution": "Data: DataMeet railways dataset (CC0).",
        "source_url": SOURCE,
        "row_trains": str(len(by_train)),
        "row_stops": str(len(stop_rows)),
        "row_stations": str(len(station_names)),
    }
    db.executemany("INSERT OR REPLACE INTO meta (key, value) VALUES (?,?)", sorted(meta.items()))
    db.commit()
    db.execute("VACUUM")
    db.commit()

    print(f"trains: {len(by_train)}  stops: {len(stop_rows)}  stations: {len(station_names)}")
    print(f"size: {out_path.stat().st_size / 1024 / 1024:.1f} MB")

    # Sanity check on a well-known train: are the stops in a sensible order?
    for number in ("12951", "12301"):
        rows = list(db.execute(
            "SELECT sl_no, station_code FROM stops WHERE train_no=? ORDER BY sl_no LIMIT 6",
            (number,),
        ))
        if rows:
            print(number, "->", ", ".join(f"{r[1]}" for r in rows))
    db.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
