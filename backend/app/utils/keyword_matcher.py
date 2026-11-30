"""Phrase matching on normalized token lists, with small typo tolerance."""
from __future__ import annotations

from rapidfuzz import fuzz


class KeywordMatcher:
    def __init__(self, fuzzy_threshold: int = 88, fuzzy_min_len: int = 5):
        self.fuzzy_threshold = fuzzy_threshold
        self.fuzzy_min_len = fuzzy_min_len

    def find(self, tokens: list[str], phrases: list[str]) -> tuple[str, int] | None:
        """Return (phrase, start_index) of the first phrase found, longest phrases first."""
        for phrase in sorted(phrases, key=lambda p: -len(p.split())):
            idx = self.index_of(tokens, phrase)
            if idx is not None:
                return phrase, idx
        return None

    def find_all(self, tokens: list[str], phrases: list[str]) -> list[str]:
        return [p for p in phrases if self.index_of(tokens, p) is not None]

    def contains(self, tokens: list[str], phrases: list[str]) -> bool:
        return self.find(tokens, phrases) is not None

    def index_of(self, tokens: list[str], phrase: str, start: int = 0) -> int | None:
        parts = phrase.lower().split()
        n = len(parts)
        if n == 0:
            return None
        for i in range(start, len(tokens) - n + 1):
            if all(self._word_match(tokens[i + j], parts[j]) for j in range(n)):
                return i
        return None

    def _word_match(self, token: str, word: str) -> bool:
        if token == word:
            return True
        if len(word) >= self.fuzzy_min_len and len(token) >= self.fuzzy_min_len:
            return fuzz.ratio(token, word) >= self.fuzzy_threshold
        return False
