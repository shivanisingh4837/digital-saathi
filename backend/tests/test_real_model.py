"""Runs the REAL sentence-transformer model. Skipped unless sentence-transformers is
installed and the model can be loaded (run scripts/setup.sh first).

    pytest -m model -v"""
import importlib.util
import os

import pytest

from app.utils.embedding_model import EmbeddingModel

pytestmark = pytest.mark.model

MODEL_ID = os.getenv("INTENT_MODEL", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


@pytest.fixture(scope="module")
def real_service(deps):
    if importlib.util.find_spec("sentence_transformers") is None:
        pytest.skip("sentence-transformers not installed (run scripts/setup.sh)")
    embedder = EmbeddingModel(MODEL_ID)
    if not embedder.load():
        pytest.skip(f"model could not be loaded: {embedder.error}")
    from app.services.understand_service import UnderstandService
    settings = deps.get_settings()
    return UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(), embedder=embedder,
        intent_examples=deps.get_data_loader().load("intent_examples.yaml"),
        keyword_rules=deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=settings.intent_threshold, top_k=settings.intent_top_k,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"],
        contact_placeholder=deps.get_commands().get("contact_placeholder", "vyakti"),
        rule_margin=settings.intent_rule_margin,
        required_words=deps.get_commands().get("intent_required_words", {}),
        phone_settings=deps.get_phone_settings())


def test_model_mode(real_service):
    assert real_service.intent_mode == "embeddings"


@pytest.mark.parametrize("text,contact,intent", [
    ("Priya ko bolo ki main aa raha hoon", "Priya", "message"),
    ("Sharma ji ko phone karo", "Sharma ji", "call"),
    ("beti se video call pe baat karao", "beti", "video_call"),
    ("bhajan chalao", None, "youtube"),
    ("aaj ka mausam batao", None, "search"),
    ("मंदिर का रास्ता बताओ", None, "maps"),
    ("kya ye message fraud hai", None, "scam_check"),
    ("राहुल को फोन लगाओ", "राहुल", "call"),
    ("dawai ka time ho gaya", None, "unknown"),
    ("mandir kaise jaun", None, "maps"),
    ("mujhe ek 56789027 ka contact add krna h", "Priya", "add_contact"),
    ("naya contact add karo", None, "add_contact"),
    ("wifi chalu kro", None, "phone_setting"),
    ("phone ki awaaz badhao", None, "phone_setting"),
])
def test_real_intents(real_service, text, contact, intent):
    r = real_service.recognize_intent(text, contact)
    assert r.intent.value == intent, f"{text!r}: got {r.intent.value} ({r.confidence}, {r.source.value})"


def test_name_does_not_sway_intent(real_service):
    # contact named like a YouTube word must still be a call
    assert real_service.recognize_intent("Bhajan ko phone lagao", "Bhajan").intent.value == "call"
