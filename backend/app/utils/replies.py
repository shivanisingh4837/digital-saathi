"""UNUSED: the backend no longer returns spoken lines (the app owns wording). Safe to delete.
All Hindi/Hinglish lines the backend used to speak, loaded from data/replies.yaml."""
from __future__ import annotations


class Replies:
    def __init__(self, lines: dict[str, str]):
        self._lines = lines

    def get(self, key: str, **values: object) -> str:
        template = self._lines.get(key, "")
        try:
            return template.format(**values)
        except (KeyError, IndexError):
            return template
