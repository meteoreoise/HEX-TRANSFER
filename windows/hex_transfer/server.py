from __future__ import annotations

import threading
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Header, HTTPException, Request, status
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field

from .config import AppConfig
from .database import TransferDatabase
from .security import safe_child, safe_filename
from .storage import allocate_unique_path, sha256_file


class UploadStart(BaseModel):
    filename: str = Field(min_length=1, max_length=255)
    size: int = Field(ge=0)
    sha256: str = Field(min_length=64, max_length=64)
    mime_type: str | None = None


class TransferService:
    def __init__(self, config: AppConfig):
        self.config = config
        self.config.ensure_directories()
        self._uploads: dict[str, dict[str, Any]] = {}
        self._lock = threading.RLock()
        self.database = TransferDatabase(config.database_path)

    def metadata(self, path: Path) -> dict[str, Any]:
        stat = path.stat()
        return {
            "name": path.name,
            "size": stat.st_size,
            "modified_at": datetime.fromtimestamp(stat.st_mtime, tz=timezone.utc).isoformat(),
        }

    def begin(self, request: UploadStart) -> dict[str, Any]:
        filename = safe_filename(request.filename)
        upload_id = uuid.uuid4().hex
        partial_path = self.config.partial_dir / f"{upload_id}.part"
        partial_path.touch()
        with self._lock:
            self._uploads[upload_id] = {
                "filename": filename,
                "size": request.size,
                "sha256": request.sha256.lower(),
                "mime_type": request.mime_type,
                "path": partial_path,
                "received": 0,
                "status": "pending",
                "created_at": datetime.now(timezone.utc).isoformat(),
            }
        self.database.start(upload_id, filename, request.size, "iphone_to_windows", request.sha256.lower())
        return {"upload_id": upload_id, "offset": 0, "status": "pending"}

    def get_upload(self, upload_id: str) -> dict[str, Any]:
        with self._lock:
            upload = self._uploads.get(upload_id)
        if not upload:
            raise HTTPException(status_code=404, detail="upload not found")
        return upload

    def status(self, upload_id: str) -> dict[str, Any]:
        upload = self.get_upload(upload_id)
        return {
            "upload_id": upload_id,
            "status": upload["status"],
            "received": upload["received"],
            "size": upload["size"],
        }

    async def append_chunk(self, upload_id: str, offset: int, request: Request) -> dict[str, Any]:
        upload = self.get_upload(upload_id)
        if offset != upload["received"]:
            raise HTTPException(status_code=409, detail={"code": "OFFSET_MISMATCH", "expected_offset": upload["received"]})
        if upload["status"] not in {"pending", "transferring"}:
            raise HTTPException(status_code=409, detail="upload is not active")

        total = upload["received"]
        with upload["path"].open("ab") as handle:
            async for chunk in request.stream():
                if not chunk:
                    continue
                total += len(chunk)
                if total > upload["size"]:
                    raise HTTPException(status_code=413, detail="upload is larger than declared size")
                handle.write(chunk)
        upload["received"] = total
        upload["status"] = "transferring"
        return {"upload_id": upload_id, "received": total, "next_offset": total}

    def complete(self, upload_id: str) -> dict[str, Any]:
        upload = self.get_upload(upload_id)
        if upload["received"] != upload["size"]:
            raise HTTPException(status_code=409, detail={"code": "SIZE_MISMATCH", "received": upload["received"], "size": upload["size"]})
        actual_hash = sha256_file(upload["path"])
        if actual_hash.lower() != upload["sha256"]:
            upload["status"] = "failed"
            self.database.finish(upload_id, "failed", "HASH_MISMATCH")
            raise HTTPException(status_code=409, detail={"code": "HASH_MISMATCH", "expected": upload["sha256"], "actual": actual_hash})
        destination = allocate_unique_path(self.config.received_dir, upload["filename"])
        upload["path"].replace(destination)
        upload["status"] = "completed"
        upload["destination"] = destination
        self.database.finish(upload_id, "completed")
        return {"status": "completed", **self.metadata(destination), "sha256": actual_hash}

    def cancel(self, upload_id: str) -> None:
        upload = self.get_upload(upload_id)
        try:
            upload["path"].unlink(missing_ok=True)
        finally:
            upload["status"] = "cancelled"
            self.database.finish(upload_id, "cancelled")


def create_app(config: AppConfig | None = None) -> FastAPI:
    config = config or AppConfig(Path(__file__).resolve().parents[1] / "data")
    config.load_or_create_token()
    service = TransferService(config)
    app = FastAPI(title="HEX TRANSFER", version="0.1.0")
    app.state.config = config
    app.state.transfers = service

    def require_token(x_hex_token: str | None) -> None:
        if not x_hex_token or x_hex_token != config.token:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="invalid token")

    @app.get("/api/health")
    def health() -> dict[str, str]:
        return {"status": "ready", "version": "0.1.0"}

    @app.get("/api/files")
    def list_files(x_hex_token: str | None = Header(default=None)) -> dict[str, list[dict[str, Any]]]:
        require_token(x_hex_token)
        files = [service.metadata(path) for path in sorted(config.shared_dir.iterdir()) if path.is_file()]
        return {"files": files}

    @app.get("/api/files/{name}")
    def download_file(name: str, x_hex_token: str | None = Header(default=None)) -> FileResponse:
        require_token(x_hex_token)
        try:
            path = safe_child(config.shared_dir, name)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail="invalid path") from exc
        if not path.is_file():
            raise HTTPException(status_code=404, detail="file not found")
        return FileResponse(path, filename=path.name, media_type="application/octet-stream")

    @app.post("/api/uploads/start")
    def start_upload(payload: UploadStart, x_hex_token: str | None = Header(default=None)) -> dict[str, Any]:
        require_token(x_hex_token)
        try:
            return service.begin(payload)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

    @app.put("/api/uploads/{upload_id}")
    async def upload_chunk(upload_id: str, request: Request, offset: int = 0, x_hex_token: str | None = Header(default=None)) -> dict[str, Any]:
        require_token(x_hex_token)
        return await service.append_chunk(upload_id, offset, request)

    @app.get("/api/uploads/{upload_id}/status")
    def upload_status(upload_id: str, x_hex_token: str | None = Header(default=None)) -> dict[str, Any]:
        require_token(x_hex_token)
        return service.status(upload_id)

    @app.post("/api/uploads/{upload_id}/complete")
    def complete_upload(upload_id: str, x_hex_token: str | None = Header(default=None)) -> dict[str, Any]:
        require_token(x_hex_token)
        return service.complete(upload_id)

    @app.delete("/api/uploads/{upload_id}")
    def delete_upload(upload_id: str, x_hex_token: str | None = Header(default=None)) -> dict[str, str]:
        require_token(x_hex_token)
        service.cancel(upload_id)
        return {"status": "cancelled"}

    @app.get("/api/history")
    def history(limit: int = 100, x_hex_token: str | None = Header(default=None)) -> dict[str, Any]:
        require_token(x_hex_token)
        return {"transfers": service.database.list_recent(limit)}

    return app
