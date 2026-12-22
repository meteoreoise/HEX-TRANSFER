from __future__ import annotations

from pathlib import Path


def safe_child(root: Path, requested_name: str) -> Path:
    """Resolve a user path and reject traversal outside root."""
    if not requested_name or "\x00" in requested_name:
        raise ValueError("invalid path")
    candidate = (root / requested_name).resolve()
    root_resolved = root.resolve()
    if candidate != root_resolved and root_resolved not in candidate.parents:
        raise ValueError("path outside allowed directory")
    return candidate


def safe_filename(filename: str) -> str:
    filename = Path(filename).name.strip()
    if not filename or filename in {".", ".."} or "\x00" in filename:
        raise ValueError("invalid filename")
    return filename.replace("/", "_").replace("\\", "_")
