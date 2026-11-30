"""Application settings. Every value is optional and has a safe default,
so the app starts with no .env file and no API keys."""
from __future__ import annotations

import os
from functools import lru_cache
from dataclasses import dataclass, field
from pathlib import Path

APP_DIR = Path(__file__).resolve().parent.parent   # backend/app


def _env_bool(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None or value.strip() == "":
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def _env_int(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, default))
    except (TypeError, ValueError):
        return default


def _env_list(name: str, default: tuple[str, ...]) -> tuple[str, ...]:
    value = os.getenv(name, "")
    items = tuple(v.strip() for v in value.split(",") if v.strip())
    return items or default


def _env_float(name: str, default: float) -> float:
    try:
        return float(os.getenv(name, default))
    except (TypeError, ValueError):
        return default


@dataclass(frozen=True)
class Settings:
    app_name: str = "Digital Saathi API"
    version: str = "0.1.0"
    data_dir: Path = APP_DIR / "data"
    static_dir: Path = APP_DIR / "static"

    # Intent detection: "embeddings" (sentence-transformer, falls back to keywords
    # if the model cannot load) or "keywords" (rules only, no model).
    intent_backend: str = field(default_factory=lambda: os.getenv("INTENT_BACKEND", "embeddings").strip().lower())
    intent_model: str = field(default_factory=lambda: os.getenv(
        "INTENT_MODEL", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"))
    intent_threshold: float = field(default_factory=lambda: _env_float("INTENT_THRESHOLD", 0.85))
    intent_top_k: int = 5            # rows shown by scripts/try_intent --explain
    intent_rule_margin: float = field(default_factory=lambda: _env_float("INTENT_RULE_MARGIN", 0.1))

    # LLM is OFF in this prototype. Kept here so later code has one place to read it.
    llm_enabled: bool = field(default_factory=lambda: _env_bool("LLM_ENABLED", False))
    llm_provider: str = field(default_factory=lambda: os.getenv("LLM_PROVIDER", "none"))
    llm_api_key: str = field(default_factory=lambda: os.getenv("LLM_API_KEY", ""), repr=False)

    # Input limits (mirrors the Flutter side).
    max_command_chars: int = 500
    max_message_chars: int = 4000
    max_speak_chars: int = 600

    # Security (see core/security.py)
    cors_origins: tuple[str, ...] = field(default_factory=lambda: _env_list("CORS_ORIGINS", ("*",)))
    max_body_bytes: int = field(default_factory=lambda: _env_int("MAX_BODY_BYTES", 16_384))
    rate_limit_per_minute: int = field(default_factory=lambda: _env_int("RATE_LIMIT_PER_MINUTE", 60))
    # API keys the app must send in the X-API-Key header (comma-separated, so a new key can be
    # added before the old one is removed). Empty = no key check (local development and tests).
    api_keys: tuple[str, ...] = field(default_factory=lambda: _env_list("API_KEYS", ()), repr=False)

    # /api/ask AI steps (Gemini, Google AI Studio key) and official videos (YouTube Data API key).
    # No key -> that part is skipped and the answer falls back (settings screen / channel search link).
    gemini_api_key: str = field(default_factory=lambda: os.getenv("GEMINI_API_KEY", "").strip(), repr=False)
    gemini_model: str = field(default_factory=lambda: os.getenv("GEMINI_MODEL", "gemini-flash-latest").strip())
    gemini_timeout_s: float = field(default_factory=lambda: _env_float("GEMINI_TIMEOUT_S", 8.0))
    youtube_api_key: str = field(default_factory=lambda: os.getenv("YOUTUBE_API_KEY", "").strip(), repr=False)

    # /api/ask answer cache: each answer expires this long after it was stored.
    ask_cache_ttl_hours: float = field(default_factory=lambda: _env_float("ASK_CACHE_TTL_HOURS", 24.0))
    ask_cache_max_entries: int = field(default_factory=lambda: _env_int("ASK_CACHE_MAX_ENTRIES", 1000))

    @property
    def llm_ready(self) -> bool:
        return self.llm_enabled and bool(self.llm_api_key)


@lru_cache
def get_settings() -> Settings:
    return Settings()
