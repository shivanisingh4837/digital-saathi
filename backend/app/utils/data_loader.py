"""Loads the editable YAML files in app/data. Keeping word lists and examples in
YAML lets the team change Hindi words without touching code."""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path
from typing import Any

import yaml


class DataLoader:
    def __init__(self, data_dir: Path):
        self.data_dir = Path(data_dir)

    def load(self, relative_path: str) -> Any:
        return _read_yaml(str(self.data_dir / relative_path))


@lru_cache(maxsize=64)
def _read_yaml(path: str) -> Any:
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh) or {}
