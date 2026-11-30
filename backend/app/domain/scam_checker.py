"""Rule-based scam red flags (based on RBI BE(A)WARE and the I4C handbook).
Never says a message is safe: it only reports what it found."""
from __future__ import annotations

import re

from app.utils.keyword_matcher import KeywordMatcher
from app.domain.models import Flag, Tokens

URL_PATTERN = re.compile(
    r"(https?://\S+|www\.\S+|\b[\w-]+\.(?:com|in|net|org|xyz|top|info|link|ly|me|co|app|site|online)(?:/\S*)?)",
    re.IGNORECASE)


class ScamChecker:
    def __init__(self, rules: list[dict], matcher: KeywordMatcher):
        # each rule: {id, phrases, source, type?: "url"}; the app maps the id to its own wording
        self.rules = rules
        self.m = matcher

    def check(self, raw_text: str, tokens: Tokens) -> list[Flag]:
        flags: list[Flag] = []
        for rule in self.rules:
            matched = self._match(rule, raw_text, tokens)
            if matched:
                flags.append(Flag(id=rule["id"], matched=matched, source=rule.get("source", "")))
        return flags

    def _match(self, rule: dict, raw_text: str, tokens: Tokens) -> str | None:
        if rule.get("type") == "url":
            found = URL_PATTERN.search(raw_text)
            return found.group(0) if found else None
        hit = self.m.find(tokens.norm, rule.get("phrases", []))
        return hit[0] if hit else None
