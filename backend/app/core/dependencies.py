"""Dependency providers (the standard FastAPI way).

Each provider builds one object and is cached with @lru_cache, so the object is
created once and reused by every request (the embedding model and the YAML word
lists are loaded only once). Routes ask for a service with Depends(...):

    @router.post("/understand")
    def understand(body: UnderstandRequestDTO,
                   service: UnderstandService = Depends(get_understand_service)): ...

Tests can swap any provider with app.dependency_overrides[provider] = fake."""
from __future__ import annotations

from functools import lru_cache

from app.core.config import Settings, get_settings
from app.domain.content_checker import ContentChecker
from app.domain.intent_classifier import KeywordIntentRules
from app.domain.money_guard import MoneyGuard
from app.domain.phone_validator import PhoneValidator
from app.domain.scam_checker import ScamChecker
from app.domain.slots.base import SlotExtractor
from app.domain.slots.contact_target import ContactTargetSlots
from app.domain.slots.maps import MapsSlots
from app.domain.slots.media import MediaSlots
from app.domain.slots.message import MessageSlots
from app.domain.speakable_text import SpeakableText
from app.services.ask_service import AskService
from app.services.contact_service import ContactService
from app.services.health_service import HealthService
from app.services.scam_check_service import ScamCheckService
from app.services.understand_service import UnderstandService
from app.utils.data_loader import DataLoader
from app.utils.embedding_model import EmbeddingModel
from app.utils.keyword_matcher import KeywordMatcher
from app.utils.spoken_numbers import SpokenNumberParser
from app.utils.text_processor import TextProcessor
from app.utils.ttl_cache import TTLCache
from app.utils.gemini_client import GeminiClient
from app.utils.youtube_client import YouTubeClient
from app.domain.ai_steps import AIStepWriter
from app.domain.phone_settings import PhoneSettings
from app.domain.task_matcher import TaskMatcher, load_tasks
from app.domain.video_finder import VideoFinder


# ---- data -------------------------------------------------------------------
@lru_cache
def get_data_loader() -> DataLoader:
    return DataLoader(get_settings().data_dir)


@lru_cache
def get_commands() -> dict:
    return get_data_loader().load("keywords/commands.yaml")




# ---- utils ------------------------------------------------------------------
@lru_cache
def get_text_processor() -> TextProcessor:
    return TextProcessor(get_commands().get("spelling_variants", {}))


@lru_cache
def get_keyword_matcher() -> KeywordMatcher:
    return KeywordMatcher()


@lru_cache
def get_spoken_number_parser() -> SpokenNumberParser:
    return SpokenNumberParser()


@lru_cache
def get_embedding_model() -> EmbeddingModel | None:
    settings = get_settings()
    if settings.intent_backend != "embeddings":
        return None
    model = EmbeddingModel(settings.intent_model)
    model.load()          # falls back to keyword rules if it cannot load
    return model


# ---- domain -----------------------------------------------------------------
@lru_cache
def get_money_guard() -> MoneyGuard:
    return MoneyGuard(get_data_loader().load("keywords/money.yaml"), get_keyword_matcher())


@lru_cache
def get_keyword_intent_rules() -> KeywordIntentRules:
    return KeywordIntentRules(get_commands()["intents"], get_keyword_matcher())


@lru_cache
def get_slot_extractors() -> tuple[SlotExtractor, ...]:
    words = get_commands()["slots"]
    return tuple(cls(words, get_keyword_matcher(), get_text_processor())
                 for cls in (MessageSlots, ContactTargetSlots, MediaSlots, MapsSlots))


@lru_cache
def get_content_checker() -> ContentChecker:
    return ContentChecker(get_data_loader().load("keywords/content.yaml"), get_keyword_matcher())


@lru_cache
def get_scam_checker() -> ScamChecker:
    return ScamChecker(get_data_loader().load("keywords/scam.yaml")["rules"], get_keyword_matcher())


@lru_cache
def get_speakable_text() -> SpeakableText:
    return SpeakableText(max_chars=get_settings().max_speak_chars)


@lru_cache
def get_phone_validator() -> PhoneValidator:
    countries = get_data_loader().load("countries.yaml")
    return PhoneValidator(countries["names"], guess_order=countries.get("guess_order"))



@lru_cache
def get_phone_settings() -> PhoneSettings:
    return PhoneSettings(get_data_loader().load("phone_settings.yaml"), get_keyword_matcher())


@lru_cache
def get_task_matcher() -> TaskMatcher:
    text = get_text_processor()
    return TaskMatcher(load_tasks(get_data_loader().load("lessons.yaml")), get_keyword_matcher(),
                       normalize=text.normalize_text, embedder=get_embedding_model(),
                       threshold=get_settings().intent_threshold)


@lru_cache
def get_gemini_client() -> GeminiClient:
    settings = get_settings()
    return GeminiClient(settings.gemini_api_key, settings.gemini_model, settings.gemini_timeout_s)


@lru_cache
def get_youtube_client() -> YouTubeClient:
    return YouTubeClient(get_settings().youtube_api_key)


@lru_cache
def get_ai_step_writer() -> AIStepWriter:
    return AIStepWriter(get_gemini_client(), get_phone_settings(), get_ask_cache(),
                        get_languages()["ai_names"])


@lru_cache
def get_video_finder() -> VideoFinder:
    return VideoFinder(get_youtube_client(), get_ask_cache())


@lru_cache
def get_languages() -> dict:
    """output_text_lang values shared by /api/scam-check and /api/ask (data/languages.yaml)."""
    return get_data_loader().load("languages.yaml")


@lru_cache
def get_ask_cache() -> TTLCache:
    """Shared /api/ask answer cache (one per server copy)."""
    settings = get_settings()
    return TTLCache(ttl_seconds=settings.ask_cache_ttl_hours * 3600, max_entries=settings.ask_cache_max_entries)


# ---- services (one per API) ---------------------------------------------------
@lru_cache
def get_understand_service() -> UnderstandService:
    settings = get_settings()
    return UnderstandService(
        text=get_text_processor(),
        money_guard=get_money_guard(),
        embedder=get_embedding_model(),
        intent_examples=get_data_loader().load("intent_examples.yaml"),
        keyword_rules=get_keyword_intent_rules(),
        extractors=list(get_slot_extractors()),
        threshold=settings.intent_threshold,
        top_k=settings.intent_top_k,
        rule_margin=settings.intent_rule_margin,
        matcher=get_keyword_matcher(),
        slot_words=get_commands()["slots"],
        contact_placeholder=get_commands().get("contact_placeholder", "vyakti"),
        required_words=get_commands().get("intent_required_words", {}),
        phone_settings=get_phone_settings(),
    )


@lru_cache
def get_scam_check_service() -> ScamCheckService:
    return ScamCheckService(get_text_processor(), get_content_checker(),
                            {"languages": get_languages()["accepted"],
                             "messages": get_data_loader().load("blocked_text_messages.yaml")["messages"]})


@lru_cache
def get_contact_service() -> ContactService:
    commands = get_commands()
    return ContactService(get_text_processor(), get_spoken_number_parser(), get_phone_validator(),
                          commands["contact_stop_words"],
                          connectors=commands.get("contact_name_connectors"),
                          markers=commands.get("contact_name_markers"),
                          max_name_words=commands.get("contact_name_max_words", 4))


@lru_cache
def get_ask_service() -> AskService:
    return AskService(text=get_text_processor(), money_guard=get_money_guard(),
                      phone_settings=get_phone_settings(), tasks=get_task_matcher(),
                      steps=get_ai_step_writer(), videos=get_video_finder(),
                      languages=get_languages()["accepted"])


@lru_cache
def get_health_service() -> HealthService:
    return HealthService(get_settings(), get_understand_service().intent_mode)


def warm_up() -> None:
    """Build everything at startup so the first request is not slow (model load)."""
    for provider in (get_understand_service, get_scam_check_service, get_contact_service,
                     get_ask_service, get_health_service):
        provider()


def clear_cache() -> None:
    """Forget every cached object (used by tests after changing settings)."""
    for value in list(globals().values()):
        if callable(value) and hasattr(value, "cache_clear"):
            value.cache_clear()
    get_settings.cache_clear()
