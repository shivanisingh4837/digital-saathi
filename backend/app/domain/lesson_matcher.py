"""Matches a 'kaise karte hain?' question to one of the fixed lessons."""
from __future__ import annotations

from app.utils.keyword_matcher import KeywordMatcher
from app.domain.models import Lesson, Tokens


class LessonMatcher:
    def __init__(self, lessons: list[Lesson], matcher: KeywordMatcher):
        self.lessons = lessons
        self.m = matcher

    def match(self, tokens: Tokens) -> Lesson | None:
        best: tuple[int, Lesson] | None = None
        for lesson in self.lessons:
            # longer (more specific) phrases count more: "video call" beats "call"
            score = sum(len(k.split()) for k in self.m.find_all(tokens.norm, lesson.keywords))
            if score and (best is None or score > best[0]):
                best = (score, lesson)
        return best[1] if best else None
