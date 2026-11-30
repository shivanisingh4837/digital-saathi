"""Converts spoken digits ("nau aath saat ...", "double nau", "plus ek") to a digit string."""
from __future__ import annotations

import re

_DIGIT_WORDS = {
    # Hinglish
    "shunya": "0", "shuny": "0", "sunya": "0", "zero": "0", "jiro": "0",
    "ek": "1", "do": "2", "teen": "3", "tin": "3", "char": "4", "chaar": "4",
    "paanch": "5", "panch": "5", "pach": "5", "chhe": "6", "che": "6", "chhah": "6", "chah": "6",
    "saat": "7", "sat": "7", "aath": "8", "ath": "8", "nau": "9",
    # English
    "one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
    "six": "6", "seven": "7", "eight": "8", "nine": "9", "oh": "0",
}
_MULTIPLIERS = {"double": 2, "dabal": 2, "dubal": 2, "triple": 3, "tripal": 3, "tribal": 3}
_PLUS_WORDS = {"plus", "+"}
# "do" is both "2" and a verb ending ("jod do", "likh do"). After these words it is a verb.
_VERB_BEFORE_DO = {"jod", "likh", "bata", "kar", "save", "bhej", "de", "le", "rakh", "daal", "dal"}
_DIGITS = re.compile(r"^\+?\d+$")


class SpokenNumberParser:
    def parse(self, tokens: list[str]) -> tuple[str, list[str]]:
        """Return (digits, leftover_words). digits may start with '+'.

        Only the longest run of number-like tokens is used; words outside it
        are returned as leftovers (e.g. the contact's name)."""
        runs: list[tuple[int, int]] = []
        start = None
        for i, tok in enumerate(tokens):
            if self._is_number_token(tok):
                start = i if start is None else start
            else:
                if start is not None:
                    runs.append((start, i))
                start = None
        if start is not None:
            runs.append((start, len(tokens)))
        runs = [self._drop_verb_do(tokens, a, b) for a, b in runs]
        runs = [self._drop_article_edges(tokens, a, b) for a, b in runs]
        runs = [(a, b) for a, b in runs if a < b]
        if not runs:
            return "", list(tokens)

        best = max(runs, key=lambda r: self._digit_count(tokens[r[0]:r[1]]))
        digits = self._to_digits(tokens[best[0]:best[1]])
        leftovers = tokens[:best[0]] + tokens[best[1]:]
        return digits, leftovers

    # ---- helpers ----------------------------------------------------------
    @staticmethod
    def _drop_verb_do(tokens: list[str], a: int, b: int) -> tuple[int, int]:
        if tokens[a] == "do" and a > 0 and tokens[a - 1] in _VERB_BEFORE_DO:
            return a + 1, b
        return a, b

    @staticmethod
    def _drop_article_edges(tokens: list[str], a: int, b: int) -> tuple[int, int]:
        """A digit WORD at the edge of a run, right next to written digits, is ordinary speech:
        "mujhe ek 9876543210" = "a 9876543210", "9876543210 do" = "give". Fully spoken
        numbers ("nau aath saat ...") have no written digits next to them and stay as they are."""
        while b - a >= 2 and tokens[a] in _DIGIT_WORDS and _DIGITS.match(tokens[a + 1]):
            a += 1
        while b - a >= 2 and tokens[b - 1] in _DIGIT_WORDS and _DIGITS.match(tokens[b - 2]):
            b -= 1
        return a, b

    def _is_number_token(self, tok: str) -> bool:
        return (tok in _DIGIT_WORDS or tok in _MULTIPLIERS or tok in _PLUS_WORDS
                or bool(_DIGITS.match(tok)))

    def _digit_count(self, toks: list[str]) -> int:
        return len(self._to_digits(toks).lstrip("+"))

    def _to_digits(self, toks: list[str]) -> str:
        out: list[str] = []
        repeat = 1
        for tok in toks:
            if tok in _PLUS_WORDS:
                if not out:
                    out.append("+")
                continue
            if tok in _MULTIPLIERS:
                repeat = _MULTIPLIERS[tok]
                continue
            if tok in _DIGIT_WORDS:
                out.append(_DIGIT_WORDS[tok] * repeat)
            elif _DIGITS.match(tok):
                if tok.startswith("+") and not out:
                    out.append("+")
                out.append(tok.lstrip("+") * repeat if repeat > 1 and len(tok.lstrip("+")) == 1 else tok.lstrip("+"))
            repeat = 1
        result = "".join(out)
        if result.startswith("00"):
            result = "+" + result[2:]
        return result
