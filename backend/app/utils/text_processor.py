"""Text normalization shared by every feature.

Turns raw speech-to-text output (Roman Hinglish, Devanagari, or a mix) into
aligned token lists:
  * original: the words exactly as received (used for the message the elder sends)
  * norm:     lowercased, Roman-script, spelling-normalized (used for matching)
Both lists always have the same length, so an index found in `norm` can be used
to cut the exact words out of `original`.
"""
from __future__ import annotations

import re
import unicodedata

from indic_transliteration import sanscript
from indic_transliteration.sanscript import transliterate

from app.utils.tokens import Tokens

_DEVANAGARI = re.compile(r"[ऀ-ॿ]")
_DEVANAGARI_CONSONANT_END = re.compile(r"[क-हक़-य़]$")
_STRIP_PUNCT = re.compile(r"^[^\wऀ-ॿ+₹]+|[^\wऀ-ॿ]+$")
_DEVANAGARI_DIGITS = str.maketrans("०१२३४५६७८९", "0123456789")

# ITRANS output -> simple Hinglish spelling.
_ITRANS_MAP = [
    ("aa", "a"), ("A", "a"), ("ii", "i"), ("I", "i"), ("uu", "u"), ("U", "u"),
    ("RRi", "ri"), ("R^i", "ri"), ("~N", "n"), ("~n", "n"), ("N", "n"), ("M", "n"),
    (".n", "n"), (".N", "n"), ("Sh", "sh"), ("sh", "sh"), ("Ch", "chh"), ("T", "t"),
    ("D", "d"), ("H", "h"), (".a", ""), ("^", ""), ("~", ""), (".", ""),
]


class TextProcessor:
    """Stateless helpers for cleaning and tokenizing text."""

    def __init__(self, spelling_variants: dict[str, str] | None = None):
        # e.g. {"msg": "message", "fon": "phone", "maisej": "message"}
        self.spelling_variants = {k.lower(): v.lower() for k, v in (spelling_variants or {}).items()}

    # ---- public API -----------------------------------------------------
    def tokenize(self, text: str) -> Tokens:
        text = unicodedata.normalize("NFC", text or "").strip()
        original: list[str] = []
        norm: list[str] = []
        for raw in text.split():
            cleaned = _STRIP_PUNCT.sub("", raw)
            if not cleaned:
                continue
            original.append(cleaned)
            norm.append(self.normalize_word(cleaned))
        return Tokens(original=original, norm=norm)

    def normalize_word(self, word: str) -> str:
        word = word.translate(_DEVANAGARI_DIGITS)
        if _DEVANAGARI.search(word):
            word = self.to_roman(word)
        word = word.lower()
        word = self.spelling_variants.get(word, word)
        return word

    def normalize_text(self, text: str) -> str:
        return " ".join(self.tokenize(text).norm)

    @staticmethod
    def to_roman(word: str) -> str:
        """Devanagari -> plain Hinglish (best effort, for matching only)."""
        if not _DEVANAGARI.search(word):
            return word
        word = word.replace("\u0949", "\u094B").replace("\u0911", "\u0913")  # ॉ/ऑ (English 'o') -> ो/ओ
        word = word.replace("\u093C", "")                                       # drop nukta (ज़ -> ज)
        roman = transliterate(word, sanscript.DEVANAGARI, sanscript.ITRANS)
        for src, dst in _ITRANS_MAP:
            roman = roman.replace(src, dst)
        # Schwa deletion: ITRANS writes the inherent vowel ("bhajana");
        # spoken Hindi drops it at the end of a word ("bhajan").
        if _DEVANAGARI_CONSONANT_END.search(word) and roman.endswith("a") and len(roman) > 2:
            roman = roman[:-1]
        return roman.lower()

    @staticmethod
    def join(words: list[str]) -> str:
        return " ".join(w for w in words if w).strip()

    @staticmethod
    def truncate(text: str, max_chars: int) -> tuple[str, bool]:
        if len(text) <= max_chars:
            return text, False
        cut = text[:max_chars].rsplit(" ", 1)[0]
        return cut, True
