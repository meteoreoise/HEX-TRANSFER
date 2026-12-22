from __future__ import annotations

import json
import secrets
from dataclasses import dataclass
from pathlib import Path


@dataclass
class AppConfig:
    root: Path
    host: str = "0.0.0.0"
    port: int = 8765
    token: str = ""

    @property
    def shared_dir(self) -> Path:
        return self.root / "shared"

    @property
    def received_dir(self) -> Path:
        return self.root / "received"

    @property
    def partial_dir(self) -> Path:
        return self.root / "partial"

    @property
    def database_path(self) -> Path:
        return self.root / "hex-transfer.db"

    @property
    def settings_path(self) -> Path:
        return self.root / "settings.json"

    def ensure_directories(self) -> None:
        self.root.mkdir(parents=True, exist_ok=True)
        self.shared_dir.mkdir(parents=True, exist_ok=True)
        self.received_dir.mkdir(parents=True, exist_ok=True)
        self.partial_dir.mkdir(parents=True, exist_ok=True)

    def load_or_create_token(self) -> str:
        self.ensure_directories()
        try:
            data = json.loads(self.settings_path.read_text(encoding="utf-8"))
            token = str(data.get("token", "")).strip()
        except (OSError, ValueError):
            token = ""
        if not token:
            token = secrets.token_urlsafe(24)
            self.settings_path.write_text(json.dumps({"token": token}, indent=2), encoding="utf-8")
        self.token = token
        return token
