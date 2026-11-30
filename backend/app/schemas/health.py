"""GET /api/health"""
from __future__ import annotations

from app.schemas.base import ResponseDTO


class HealthResponseDTO(ResponseDTO):
    status: str
    version: str
    intent_mode: str          # "embeddings" | "keywords"
    model: str                # "ready" | "not_loaded"
    llm: str                  # "ready" (Gemini key set: AI steps on) | "off"
    youtube: str              # "ready" (live official-channel search) | "off" (checked ids / search links)
