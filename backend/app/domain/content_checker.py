"""Decides whether a message is OK to read aloud (abusive / sexual / threat / hate)."""
from __future__ import annotations

from app.utils.keyword_matcher import KeywordMatcher
from app.schemas.enums import ContentCategory
from app.domain.models import ContentResult, Tokens

# Order matters: a threat is reported before abuse, because threats also trigger a family alert.
_ORDER = [ContentCategory.THREAT, ContentCategory.SEXUAL, ContentCategory.HATE, ContentCategory.ABUSIVE]


class ContentChecker:
    def __init__(self, categories: dict[str, list[str]], matcher: KeywordMatcher):
        self.categories = {ContentCategory(k): v for k, v in categories.items()}
        self.m = matcher

    def check(self, tokens: Tokens) -> ContentResult:
        for category in _ORDER:
            hit = self.m.find(tokens.norm, self.categories.get(category, []))
            if hit:
                return ContentResult(readable=False, category=category, matched=hit[0])
        return ContentResult(readable=True)
