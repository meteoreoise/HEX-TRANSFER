from __future__ import annotations

import json
from pathlib import Path

import qrcode


def make_pairing_payload(host: str, port: int, token: str, tls: bool = False) -> str:
    payload = {
        "app": "HEX TRANSFER",
        "version": 1,
        "host": host,
        "port": port,
        "token": token,
        "tls": tls,
    }
    return json.dumps(payload, ensure_ascii=False, separators=(",", ":"))


def write_pairing_qr(payload: str, destination: Path) -> Path:
    destination.parent.mkdir(parents=True, exist_ok=True)
    image = qrcode.make(payload)
    image.save(destination)
    return destination
