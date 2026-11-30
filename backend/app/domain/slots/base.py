"""Slot extraction: after the intent is known, pull out who / what / query.

One extractor class per intent family (strategy pattern). Adding an intent =
one new subclass + its words in data/keywords/commands.yaml."""
from __future__ import annotations

from abc import ABC, abstractmethod

from app.utils.keyword_matcher import KeywordMatcher
from app.utils.text_processor import TextProcessor
from app.schemas.enums import Intent
from app.domain.models import Slots, Tokens


class SlotExtractor(ABC):
    intents: tuple[Intent, ...] = ()

    def __init__(self, words: dict[str, list[str]], matcher: KeywordMatcher, text: TextProcessor):
        self.w = words
        self.m = matcher
        self.text = text

    @abstractmethod
    def extract(self, tokens: Tokens, intent: Intent) -> Slots: ...

    # ---- shared helpers for subclasses --------------------------------------
    def find_connector(self, tokens: Tokens, start: int = 0) -> int | None:
        """Index of the first 'ko' / 'se' / 'ka' style connector after the name."""
        for i in range(start, len(tokens)):
            if tokens.norm[i] in self.w.get("connectors", []):
                return i
        return None

    def contact_name(self, tokens: Tokens, end: int) -> str | None:
        """Words before the connector, minus command words. Returned in Roman script."""
        stop = set(self.w.get("name_stop_words", []))
        words = [w for w in tokens.norm[:end] if w not in stop]
        name = TextProcessor.join(words)
        return name or None

    def strip_words(self, tokens: Tokens, stop_key: str, start: int = 0, end: int | None = None) -> str:
        """Original words in [start:end) without the given command words."""
        stop = set(self.w.get(stop_key, []))
        end = len(tokens) if end is None else end
        kept = [tokens.original[i] for i in range(start, end) if tokens.norm[i] not in stop]
        return TextProcessor.join(kept)
