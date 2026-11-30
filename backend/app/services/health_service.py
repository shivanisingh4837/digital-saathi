"""/api/health"""
from __future__ import annotations

from app.core.config import Settings
from app.schemas.health import HealthResponseDTO


class HealthService:
    def __init__(self, settings: Settings, intent_mode: str):
        self.settings = settings
        self.intent_mode = intent_mode

    def handle(self, _request: None = None) -> HealthResponseDTO:
        return HealthResponseDTO(
            status="ok", version=self.settings.version, intent_mode=self.intent_mode,
            model="ready" if self.intent_mode == "embeddings" else "not_loaded",
            llm="ready" if self.settings.gemini_api_key else "off",
            youtube="ready" if self.settings.youtube_api_key else "off")
