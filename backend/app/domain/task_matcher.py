"""Matches a 'kaise karte hain?' question to a lesson in data/lessons.yaml.

Sentence-transformer first (nearest example sentence, like /api/understand), keyword phrases
as the fallback when the model is not loaded or no example is close enough."""
from __future__ import annotations

import logging
from dataclasses import dataclass, field

from app.domain.models import Tokens
from app.utils.embedding_model import EmbeddingModel
from app.utils.keyword_matcher import KeywordMatcher

log = logging.getLogger(__name__)


@dataclass(frozen=True)
class Task:
    id: str
    kind: str                         # "saathi" | "app_howto"
    keywords: tuple[str, ...]
    examples: tuple[str, ...]
    title: dict
    steps: dict = field(default_factory=dict)
    video: dict | None = None


@dataclass(frozen=True)
class TaskMatch:
    task: Task
    score: float
    source: str                       # "embedding" | "rules"


def load_tasks(data: dict) -> list[Task]:
    tasks = []
    for kind, key in (("saathi", "saathi"), ("app_howto", "app_howtos")):
        for item in data.get(key, []):
            tasks.append(Task(id=item["id"], kind=kind, keywords=tuple(item.get("keywords", [])),
                              examples=tuple(item.get("examples", [])), title=item["title"],
                              steps=item.get("steps", {}), video=item.get("video")))
    return tasks


class TaskMatcher:
    def __init__(self, tasks: list[Task], matcher: KeywordMatcher, normalize,
                 embedder: EmbeddingModel | None = None, threshold: float = 0.85):
        self.tasks = tasks
        self.m = matcher
        self.normalize = normalize        # str -> normalized str (same as /understand)
        self.embedder = embedder if (embedder is not None and embedder.available) else None
        self.threshold = threshold
        self._labels: list[Task] = []
        self._matrix = None
        if self.embedder is not None:
            sentences = []
            for task in tasks:
                for ex in task.examples:
                    self._labels.append(task)
                    sentences.append(self.normalize(ex))
            self._matrix = self.embedder.encode(sentences) if sentences else None

    def match(self, tokens: Tokens) -> TaskMatch | None:
        if self._matrix is not None and tokens.norm:
            import numpy as np
            scores = self._matrix @ self.embedder.encode([tokens.text])[0]
            best = int(np.argmax(scores))
            score = float(scores[best])
            if score >= self.threshold:
                return TaskMatch(self._labels[best], round(score, 3), "embedding")
            log.info("ask: best lesson example %.3f below threshold, trying keywords", score)
        return self._keywords(tokens)

    def _keywords(self, tokens: Tokens) -> TaskMatch | None:
        best: tuple[int, Task] | None = None
        for task in self.tasks:
            score = sum(len(k.split()) for k in self.m.find_all(tokens.norm, list(task.keywords)))
            if score and (best is None or score > best[0]):
                best = (score, task)
        return TaskMatch(best[1], 1.0, "rules") if best else None
