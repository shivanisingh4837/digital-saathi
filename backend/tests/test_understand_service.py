"""UnderstandService: validate_input and recognize_intent (embedding path with a fake model)."""
import pytest

from app.core.exceptions import InvalidInputError
from app.schemas.enums import Intent, Source
from app.services.understand_service import UnderstandService


# ---- validate_input ----------------------------------------------------------
@pytest.mark.parametrize("text,language,field", [
    ("", "hinglish", "text"), ("   ", "hinglish", "text"), (None, "hinglish", "text"),
    ("Rahul ko call karo", "", "language"), ("Rahul ko call karo", "  ", "language"),
])
def test_validate_input_rejects_empty(deps, text, language, field):
    with pytest.raises(InvalidInputError) as err:
        deps.get_understand_service().validate_input(text, language)
    assert err.value.field == field and err.value.detail == f"{field} is required"


def test_validate_input_trims(deps):
    assert deps.get_understand_service().validate_input("  Rahul ko call karo ", " hi ") == ("Rahul ko call karo", "hi")


# ---- recognize_intent with a fake sentence-transformer ----------------------
# numpy comes with the ML extras; only these tests need it.
needs_numpy = pytest.mark.skipif(__import__("importlib").util.find_spec("numpy") is None,
                                 reason="numpy not installed (pip install -r requirements-ml.txt)")


class FakeEmbedder:
    """Bag-of-words vectors: similar words -> similar vectors, like a tiny embedding model."""
    available = True

    def __init__(self, vocab):
        self.vocab = {w: i for i, w in enumerate(vocab)}

    def encode(self, texts):
        import numpy as np
        out = np.zeros((len(texts), len(self.vocab)))
        for r, t in enumerate(texts):
            for w in t.split():
                if w in self.vocab:
                    out[r, self.vocab[w]] = 1.0
        n = np.linalg.norm(out, axis=1, keepdims=True)
        n[n == 0] = 1
        return out / n


def make_service(deps, threshold=0.6, rules=None):
    examples = {"call": ["{contact} ko phone lagao", "{contact} ko phone milao"],
                "youtube": ["bhajan lagao", "gaane chalao"]}
    vocab = sorted({w for v in examples.values() for s in v for w in s.split()})
    return UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(),
        embedder=FakeEmbedder(vocab), intent_examples=examples,
        keyword_rules=rules or deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=threshold, top_k=3,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"])


@needs_numpy
def test_embedding_intent(deps):
    svc = make_service(deps)
    assert svc.intent_mode == "embeddings"
    r = svc.recognize_intent("Priya ko phone milao")
    assert r.intent == Intent.CALL and r.source == Source.EMBEDDING


@needs_numpy
def test_embedding_sees_masked_sentence(deps):
    svc = make_service(deps)
    seen = []
    real = svc.embedder.encode
    svc.embedder.encode = lambda texts: (seen.extend(texts), real(texts))[1]
    r = svc.recognize_intent("Priya ko phone lagao", contact="Priya")
    assert seen == ["vyakti ko phone lagao"] and r.intent == Intent.CALL


@needs_numpy
def test_low_score_falls_back_to_keywords(deps):
    r = make_service(deps, threshold=0.99).recognize_intent("aaj ka mausam kya hai")
    assert r.intent == Intent.SEARCH and r.source == Source.RULES


@needs_numpy
def test_low_score_and_no_keyword_is_unknown(deps):
    r = make_service(deps, threshold=0.99).recognize_intent("xyz abc")
    assert r.intent == Intent.UNKNOWN


def make_tie_service(deps, margin):
    """'call' example overlaps the query more; the 'bolo ki' keyword rule says message."""
    examples = {"call": ["{contact} ko bolo main aa raha"], "message": ["{contact} ko bolo ki"]}
    vocab = sorted({w for v in examples.values() for s in v for w in s.split()})
    return UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(),
        embedder=FakeEmbedder(vocab), intent_examples=examples,
        keyword_rules=deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=0.6, top_k=3,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"], rule_margin=margin)


@needs_numpy
def test_keyword_rule_wins_near_tie(deps):
    r = make_tie_service(deps, margin=0.25).recognize_intent("Priya ko bolo ki main aa raha hoon", contact="Priya")
    assert r.intent == Intent.MESSAGE and r.source == Source.RULES


@needs_numpy
def test_model_wins_when_gap_is_bigger_than_margin(deps):
    r = make_tie_service(deps, margin=0.1).recognize_intent("Priya ko bolo ki main aa raha hoon", contact="Priya")
    assert r.intent == Intent.CALL and r.source == Source.EMBEDDING


@needs_numpy
def test_margin_zero_turns_tie_break_off(deps):
    r = make_tie_service(deps, margin=0).recognize_intent("Priya ko bolo ki main aa raha hoon", contact="Priya")
    assert r.intent == Intent.CALL


@needs_numpy
def test_unknown_examples_reject_small_talk(deps):
    """With an 'unknown' group the model can say 'none of these' instead of guessing."""
    examples = {"send_photo": ["{contact} ko photo bhejo"], "unknown": ["dawai le li", "khana kha liya"]}
    vocab = sorted({w for v in examples.values() for s in v for w in s.split()})
    svc = UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(),
        embedder=FakeEmbedder(vocab), intent_examples=examples,
        keyword_rules=deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=0.5, top_k=1,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"])
    assert svc.recognize_intent("dawai le li").intent == Intent.UNKNOWN
    assert svc.recognize_intent("Priya ko photo bhejo", contact="Priya").intent == Intent.SEND_PHOTO


def make_required_service(deps):
    examples = {"send_photo": ["dawai ka photo bhejo"], "unknown": ["khana kha liya"]}
    vocab = sorted({w for v in examples.values() for s in v for w in s.split()})
    return UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(),
        embedder=FakeEmbedder(vocab), intent_examples=examples,
        keyword_rules=deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=0.3, top_k=1,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"],
        required_words=deps.get_commands()["intent_required_words"])


@needs_numpy
def test_send_photo_needs_the_word_photo(deps):
    svc = make_required_service(deps)
    assert svc.recognize_intent("dawai ka time ho gaya").intent != Intent.SEND_PHOTO
    assert svc.recognize_intent("dawai ka photo bhejo").intent == Intent.SEND_PHOTO
    assert svc.recognize_intent("दवाई का फोटो भेजो").intent == Intent.SEND_PHOTO


@needs_numpy
def test_nearest_examples_for_explain(deps):
    rows = make_required_service(deps).nearest_examples("dawai ka photo bhejo", k=1)
    assert rows[0][0] == "send_photo" and rows[0][1] == "dawai ka photo bhejo"


@needs_numpy
def test_nearest_example_beats_many_weaker_ones(deps):
    """One close 'unknown' example must beat three looser youtube ones (no score summing)."""
    examples = {"youtube": ["dawai gaana", "dawai bhajan", "dawai aarti"], "unknown": ["dawai ka time"]}
    vocab = sorted({w for v in examples.values() for s in v for w in s.split()})
    svc = UnderstandService(
        text=deps.get_text_processor(), money_guard=deps.get_money_guard(),
        embedder=FakeEmbedder(vocab), intent_examples=examples,
        keyword_rules=deps.get_keyword_intent_rules(), extractors=list(deps.get_slot_extractors()),
        threshold=0.3, top_k=5,
        matcher=deps.get_keyword_matcher(), slot_words=deps.get_commands()["slots"])
    assert svc.recognize_intent("dawai ka time").intent == Intent.UNKNOWN


@needs_numpy
def test_digits_reach_the_model_as_number(deps):
    svc = make_service(deps)
    seen = []
    real = svc.embedder.encode
    svc.embedder.encode = lambda texts: (seen.extend(texts), real(texts))[1]
    svc.recognize_intent("mujhe ek 56789027 ka contact add krna h")
    assert seen == ["mujhe ek number ka contact add karna hai"]
