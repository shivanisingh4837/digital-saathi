"""Finds what the elder wants.

Two strategies behind one class:
  * KeywordIntentRules  - ordered phrase lists, always available
  * Embedding strategy  - sentence-transformer similarity against example
                          sentences (top-k vote + threshold), used when loaded
Embeddings run first when available; if they are unsure, keyword rules get a
chance before the result becomes UNKNOWN."""
from __future__ import annotations

from collections import Counter

from app.utils.embedding_model import EmbeddingModel
from app.utils.keyword_matcher import KeywordMatcher
from app.schemas.enums import Intent, Source
from app.domain.models import IntentResult, Tokens


class KeywordIntentRules:
    def __init__(self, ordered_rules: list[dict], matcher: KeywordMatcher):
        # list order = priority order; an intent may appear more than once
        self.rules = [(Intent(r["intent"]), r["phrases"]) for r in ordered_rules]
        self.m = matcher

    def classify(self, tokens: Tokens) -> IntentResult | None:
        for intent, phrases in self.rules:
            if self.m.contains(tokens.norm, phrases):
                return IntentResult(intent, 1.0, Source.RULES)
        return None


class IntentClassifier:
    def __init__(self, rules: KeywordIntentRules, examples: dict[str, list[str]],
                 embedder: EmbeddingModel | None, text_normalizer, threshold: float, top_k: int):
        self.rules = rules
        self.embedder = embedder
        self.threshold = threshold
        self.top_k = top_k
        self._labels: list[Intent] = []
        self._matrix = None
        if embedder is not None and embedder.available:
            sentences: list[str] = []
            for name, items in examples.items():
                for s in items:
                    sentences.append(text_normalizer(s))
                    self._labels.append(Intent(name))
            if sentences:
                self._matrix = embedder.encode(sentences)

    @property
    def mode(self) -> str:
        return "embeddings" if self._matrix is not None else "keywords"

    def classify(self, tokens: Tokens) -> IntentResult:
        if not tokens.norm:
            return IntentResult(Intent.UNKNOWN, 0.0, Source.NONE)

        emb = self._classify_embedding(tokens) if self._matrix is not None else None
        if emb is not None and emb.confidence >= self.threshold:
            return emb

        rule = self.rules.classify(tokens)
        if rule is not None:
            return rule
        return IntentResult(Intent.UNKNOWN, emb.confidence if emb else 0.0, Source.NONE)

    def _classify_embedding(self, tokens: Tokens) -> IntentResult:
        import numpy as np  # only needed when the model is loaded

        vec = self.embedder.encode([tokens.text])[0]
        scores = self._matrix @ vec
        top = np.argsort(-scores)[: self.top_k]
        votes = Counter()
        for i in top:
            votes[self._labels[i]] += float(scores[i])
        best_intent, _ = votes.most_common(1)[0]
        best_score = max(float(scores[i]) for i in top if self._labels[i] == best_intent)
        return IntentResult(best_intent, round(best_score, 3), Source.EMBEDDING)
