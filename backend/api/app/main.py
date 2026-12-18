"""FastAPI fallback backend for RailPath.

Mirrors the Cloudflare Worker contract exactly, so the app cannot tell the two
apart. With no PROVIDER_KEY configured, every data endpoint returns
503 provider_not_configured in the standard envelope, never a guess.
"""

from __future__ import annotations

import os
import re
from datetime import datetime, timezone
from typing import Any

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

APP_VERSION = "0.1.0"
PROVIDER_NAME = os.environ.get("PROVIDER_NAME", "none")
PROVIDER_KEY = os.environ.get("PROVIDER_KEY", "")
ENABLE_PNR = os.environ.get("ENABLE_PNR", "false").lower() == "true"

app = FastAPI(title="RailPath API (fallback)", version=APP_VERSION)


def envelope(
    data: Any,
    *,
    source: str,
    kind: str,
    confidence: str = "none",
    cached: bool = False,
    error: str | None = None,
    message: str | None = None,
) -> dict[str, Any]:
    meta: dict[str, Any] = {
        "source": source,
        "kind": kind,
        "fetchedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "confidence": confidence,
        "cached": cached,
    }
    if error:
        meta["error"] = error
    if message:
        meta["message"] = message
    return {"data": data, "meta": meta}


def no_provider() -> JSONResponse:
    return JSONResponse(
        status_code=503,
        content=envelope(
            None,
            source="none",
            kind="unavailable",
            error="provider_not_configured",
            message="No authorised data provider is configured on this deployment.",
        ),
        headers={"cache-control": "no-store"},
    )


@app.get("/v1/health")
async def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "version": APP_VERSION,
        "provider": PROVIDER_NAME if PROVIDER_KEY else "none",
        "providerConfigured": bool(PROVIDER_KEY),
        "time": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
    }


@app.get("/v1/sources")
async def sources() -> dict[str, Any]:
    configured = bool(PROVIDER_KEY)
    return envelope(
        {
            "provider": PROVIDER_NAME if configured else "none",
            "capabilities": {
                "liveStatus": configured,
                "stationBoard": configured,
                "pnr": configured and ENABLE_PNR,
                "seatAvailability": False,
                "coachPosition": False,
            },
        },
        source=PROVIDER_NAME if configured else "none",
        kind="scheduled" if configured else "unavailable",
    )


@app.get("/v1/live/{train_number}")
async def live(train_number: str) -> JSONResponse:
    if not PROVIDER_KEY:
        return no_provider()
    if not re.fullmatch(r"[0-9]{4,5}", train_number):
        return JSONResponse(
            status_code=400,
            content=envelope(
                None,
                source="none",
                kind="unavailable",
                error="invalid_train_number",
                message="A train number is 4 or 5 digits.",
            ),
        )
    return adapter_not_implemented()


@app.get("/v1/board/{station_code}")
async def board(station_code: str) -> JSONResponse:
    if not PROVIDER_KEY:
        return no_provider()
    return adapter_not_implemented()


@app.post("/v1/pnr")
async def pnr(request: Request) -> JSONResponse:
    if not PROVIDER_KEY or not ENABLE_PNR:
        return no_provider()
    body = await request.json()
    pnr_value = str(body.get("pnr", "")).strip()
    if not re.fullmatch(r"[0-9]{10}", pnr_value):
        return JSONResponse(
            status_code=400,
            content=envelope(
                None,
                source="none",
                kind="unavailable",
                error="invalid_pnr",
                message="A PNR number is 10 digits.",
            ),
        )
    # Never log the PNR. Lookup arrives with the first real provider.
    return adapter_not_implemented()


def adapter_not_implemented() -> JSONResponse:
    return JSONResponse(
        status_code=503,
        content=envelope(
            None,
            source=PROVIDER_NAME,
            kind="unavailable",
            error="adapter_not_implemented",
            message="A provider key is configured but no adapter is implemented yet.",
        ),
    )
