#!/usr/bin/env python3
"""Build assets/data/stations.json from the DataMeet railways dataset.

Source: https://github.com/datameet/railways (stations.json, GeoJSON)
Fields used: code, name, state, zone, coordinates.

The output is deliberately small and flat so the app can search it offline:
    {"v": 1, "date": "YYYY-MM-DD", "source": "...", "stations": [ {...} ]}

Each station:
    c   code (upper case)
    n   name, cleaned for display
    ci  city (derived from the name, see CITY_SUFFIXES)
    st  state
    z   zone
    p   popularity 1..10, a HEURISTIC from the name (see popularity())

`p` is not passenger data. It is a guess used only to order results, and the
About screen says so.
"""
from __future__ import annotations

import json
import re
import sys
from datetime import date
from pathlib import Path

SOURCE = "https://github.com/datameet/railways"
LICENCE = "DataMeet railways dataset (community-maintained, open data)"

# Suffixes removed when guessing the city from a station name.
CITY_SUFFIXES = (
    "junction", "jn", "cantt", "cantonment", "terminus", "term", "central",
    "city", "town", "halt", "halt", "road", "rly", "station", "station",
    "jn.", "jct",
)

# Zone tokens that appear inside names in this dataset, e.g. "Lucknow Junction NER".
ZONE_TOKENS = {
    "NR", "NER", "NWR", "WR", "WCR", "CR", "SCR", "SR", "SWR", "SER", "SECR",
    "ER", "ECR", "ECoR", "NFR", "KR", "MR", "IR",
}

# Cities people type. If a station name contains one of these as a word, that is
# its city, which is far more reliable than stripping suffixes: "New Delhi" and
# "Adarsh Nagar Delhi" both belong to Delhi.
CITY_VOCAB = (
    "delhi", "mumbai", "kolkata", "chennai", "bengaluru", "bangalore", "hyderabad",
    "ahmedabad", "pune", "jaipur", "lucknow", "kanpur", "nagpur", "indore", "bhopal",
    "patna", "varanasi", "prayagraj", "allahabad", "agra", "nashik", "aurangabad",
    "solapur", "kolhapur", "amravati", "nanded", "akola", "latur", "dhule", "jalgaon",
    "ahmednagar", "satara", "sangli", "ratnagiri", "thane", "navi mumbai", "panvel",
    "surat", "vadodara", "rajkot", "bhavnagar", "jamnagar", "gandhinagar", "junagadh",
    "bhuj", "gwalior", "jabalpur", "ujjain", "sagar", "rewa", "satna", "chhindwara",
    "raipur", "bilaspur", "durg", "bhilai", "korba", "ranchi", "dhanbad", "bokaro",
    "jamshedpur", "gaya", "bhagalpur", "muzaffarpur", "darbhanga", "gorakhpur",
    "meerut", "moradabad", "bareilly", "aligarh", "jhansi", "ayodhya", "faizabad",
    "sultanpur", "azamgarh", "ballia", "deoria", "sitapur", "hardoi", "unnao",
    "rae bareli", "amethi", "pratapgarh", "chandigarh", "ambala", "ludhiana",
    "jalandhar", "amritsar", "pathankot", "jammu", "srinagar", "udaipur", "jodhpur",
    "kota", "ajmer", "bikaner", "alwar", "bharatpur", "bhubaneswar", "cuttack",
    "puri", "rourkela", "sambalpur", "guwahati", "dibrugarh", "silchar", "agartala",
    "imphal", "shillong", "kohima", "itanagar", "gangtok", "coimbatore", "madurai",
    "trichy", "tiruchirappalli", "salem", "erode", "tirunelveli", "thiruvananthapuram",
    "trivandrum", "kochi", "ernakulam", "kozhikode", "calicut", "thrissur", "kollam",
    "kannur", "mysuru", "mysore", "mangaluru", "mangalore", "hubballi", "hubli",
    "belagavi", "belgaum", "vijayawada", "visakhapatnam", "vizag", "guntur",
    "tirupati", "nellore", "kurnool", "warangal", "nizamabad", "karimnagar",
    "secunderabad", "dharashiv", "osmanabad", "tuljapur", "baramati", "pandharpur",
    "shirdi", "kopargaon", "manmad", "bhusaval", "jalna", "parbhani", "hingoli",
)

MAJOR_STATIONS = {
    "NDLS": 10, "CSMT": 10, "MMCT": 10, "HWH": 10, "MAS": 10, "SBC": 10,
    "SC": 10, "ADI": 10, "PUNE": 10, "BCT": 10, "LKO": 9, "LJN": 9,
    "CNB": 9, "BPL": 9, "NGP": 9, "PNBE": 9, "BSB": 9, "JP": 9, "AGC": 8,
    "JAT": 8, "GWL": 8, "ALD": 8, "GHY": 8, "BBS": 8, "RNC": 7, "RAIPUR": 7,
    "GKP": 7, "MB": 7, "DBG": 7, "MYS": 7, "TVCN": 7, "ERS": 7, "CLT": 7,
}


def clean_name(name: str) -> str:
    text = re.sub(r"\s+", " ", name).strip()
    # Drop a trailing zone token like "NER" or "NR".
    parts = text.split(" ")
    while len(parts) > 1 and parts[-1].upper() in ZONE_TOKENS:
        parts.pop()
    return " ".join(parts)


def city_of(name: str) -> str:
    text = clean_name(name)
    lowered = text.lower()
    for city in CITY_VOCAB:
        if city in lowered.split(" ") or f" {city} " in f" {lowered} ":
            return city.title()
    for suffix in sorted(CITY_SUFFIXES, key=len, reverse=True):
        if lowered.endswith(" " + suffix):
            text = text[: -(len(suffix) + 1)].strip()
            lowered = text.lower()
    # "Mumbai CSMT" style: keep the first token group when the rest is a suffix
    # word we do not know; otherwise keep the whole cleaned name.
    return text or clean_name(name)


def popularity(code: str, name: str) -> int:
    if code in MAJOR_STATIONS:
        return MAJOR_STATIONS[code]
    lowered = name.lower()
    score = 3
    if "junction" in lowered or lowered.endswith(" jn"):
        score += 2
    if "central" in lowered or "terminus" in lowered:
        score += 2
    if "cantt" in lowered:
        score += 1
    return min(score, 9)


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print("usage: build_stations.py <stations.geojson> <out.json>", file=sys.stderr)
        return 2
    raw_path, out_path = Path(argv[1]), Path(argv[2])
    data = json.loads(raw_path.read_text(encoding="utf-8"))

    seen: set[str] = set()
    stations: list[dict[str, object]] = []
    for feature in data.get("features", []):
        props = feature.get("properties", {}) or {}
        code = (props.get("code") or "").strip().upper()
        name = clean_name(props.get("name") or "")
        if not code or not name or code in seen:
            continue
        seen.add(code)

        stations.append({
            "c": code,
            "n": name,
            "ci": city_of(name),
            "st": (props.get("state") or "").strip() or None,
            "z": (props.get("zone") or "").strip() or None,
            "p": popularity(code, name),
        })

    stations.sort(key=lambda s: (-int(s["p"]), str(s["n"])))
    payload = {
        "v": 1,
        "date": date.today().isoformat(),
        "source": SOURCE,
        "licence": LICENCE,
        "stations": stations,
    }
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    cities = {}
    for s in stations:
        cities.setdefault(str(s["ci"]).lower(), []).append(s)
    multi = {c: v for c, v in cities.items() if len(v) > 1}
    print(f"stations: {len(stations)}")
    print(f"cities: {len(cities)}  with more than one station: {len(multi)}")
    print(f"size: {out_path.stat().st_size / 1024:.0f} KB")
    for city in ("lucknow", "delhi", "pune"):
        rows = cities.get(city, [])
        print(f"{city}: " + ", ".join(f"{r['c']} {r['n']}" for r in rows[:6]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
