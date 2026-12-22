from __future__ import annotations

import hashlib
from pathlib import Path

from fastapi.testclient import TestClient

from hex_transfer.config import AppConfig
from hex_transfer.server import create_app


def make_client(tmp_path: Path):
    config = AppConfig(tmp_path / "data")
    app = create_app(config)
    return TestClient(app), config


def test_health_is_public(tmp_path: Path):
    client, _ = make_client(tmp_path)
    response = client.get("/api/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ready"


def test_upload_verifies_hash_and_writes_received(tmp_path: Path):
    client, config = make_client(tmp_path)
    token = config.token
    payload = b"HEX TRANSFER test payload"
    digest = hashlib.sha256(payload).hexdigest()
    headers = {"X-HEX-Token": token}

    started = client.post("/api/uploads/start", headers=headers, json={"filename": "أغنية.mp3", "size": len(payload), "sha256": digest, "mime_type": "audio/mpeg"})
    assert started.status_code == 200
    upload_id = started.json()["upload_id"]
    chunk = client.put(f"/api/uploads/{upload_id}?offset=0", headers=headers, content=payload)
    assert chunk.status_code == 200
    completed = client.post(f"/api/uploads/{upload_id}/complete", headers=headers)
    assert completed.status_code == 200
    assert (config.received_dir / "أغنية.mp3").read_bytes() == payload


def test_invalid_token_and_path_traversal_are_rejected(tmp_path: Path):
    client, config = make_client(tmp_path)
    assert client.get("/api/files", headers={"X-HEX-Token": "wrong"}).status_code == 401
    assert client.get("/api/files/../settings.json", headers={"X-HEX-Token": config.token}).status_code in {400, 404}


def test_download_only_reads_shared(tmp_path: Path):
    client, config = make_client(tmp_path)
    (config.shared_dir / "hello.txt").write_text("hello", encoding="utf-8")
    response = client.get("/api/files", headers={"X-HEX-Token": config.token})
    assert response.status_code == 200
    assert response.json()["files"][0]["name"] == "hello.txt"
    downloaded = client.get("/api/files/hello.txt", headers={"X-HEX-Token": config.token})
    assert downloaded.status_code == 200
    assert downloaded.content == b"hello"


def test_history_records_completed_transfer(tmp_path: Path):
    client, config = make_client(tmp_path)
    payload = b"history"
    digest = hashlib.sha256(payload).hexdigest()
    headers = {"X-HEX-Token": config.token}
    started = client.post("/api/uploads/start", headers=headers, json={"filename": "history.bin", "size": len(payload), "sha256": digest})
    upload_id = started.json()["upload_id"]
    assert client.put(f"/api/uploads/{upload_id}?offset=0", headers=headers, content=payload).status_code == 200
    assert client.post(f"/api/uploads/{upload_id}/complete", headers=headers).status_code == 200
    history = client.get("/api/history", headers=headers)
    assert history.status_code == 200
    assert history.json()["transfers"][0]["status"] == "completed"
