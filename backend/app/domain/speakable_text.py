"""Prepares a message for text-to-speech: links and long numbers are not read out."""
from __future__ import annotations

import re

from app.utils.text_processor import TextProcessor
from app.domain.scam_checker import URL_PATTERN

_LONG_NUMBER = re.compile(r"\+?\d[\d\s-]{5,}\d")


class SpeakableText:
    def __init__(self, link_word: str = "ek link", number_word: str = "ek number", max_chars: int = 600):
        self.link_word = link_word
        self.number_word = number_word
        self.max_chars = max_chars

    def build(self, text: str) -> tuple[str, bool]:
        """Return (speak_text, was_cut)."""
        out = URL_PATTERN.sub(self.link_word, text)
        out = _LONG_NUMBER.sub(self.number_word, out)
        out = " ".join(out.split())
        return TextProcessor.truncate(out, self.max_chars)
