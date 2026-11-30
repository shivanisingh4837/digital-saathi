"""Thin wrapper around a sentence-transformer model.

Loaded once and shared (intent detection today, lessons/RAG later). If the
library or model is unavailable, `available` stays False and callers fall back
to keyword rules, so the app still starts."""
from __future__ import annotations

import logging

log = logging.getLogger(__name__)


class EmbeddingModel:
    def __init__(self, model_name: str):
        self.model_name = model_name
        self._model = None
        self.available = False
        self.error: str | None = None

    def load(self) -> bool:
        try:
            from sentence_transformers import SentenceTransformer  # heavy import, keep lazy
            self._model = SentenceTransformer(self.model_name, device="cpu")
            self.available = True
        except Exception as exc:  # library missing, no network at runtime, etc.
            self.error = f"{type(exc).__name__}: {exc}"
            log.warning("Embedding model not available, using keyword rules: %s", self.error)
            self.available = False
        return self.available

    def encode(self, texts: list[str]):
        if not self.available:
            raise RuntimeError("Embedding model is not loaded")
        return self._model.encode(texts, normalize_embeddings=True, convert_to_numpy=True)
