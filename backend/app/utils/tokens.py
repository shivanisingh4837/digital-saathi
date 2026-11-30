"""Aligned token lists produced by TextProcessor (original words + normalized words)."""
from __future__ import annotations

from dataclasses import dataclass


@dataclass
class Tokens:
    original: list[str]
    norm: list[str]

    @property
    def text(self) -> str:
        return " ".join(self.norm)

    def __len__(self) -> int:
        return len(self.norm)

    def original_slice(self, start: int, end: int | None = None) -> str:
        return " ".join(self.original[start:end]).strip()

    def norm_slice(self, start: int, end: int | None = None) -> str:
        return " ".join(self.norm[start:end]).strip()
