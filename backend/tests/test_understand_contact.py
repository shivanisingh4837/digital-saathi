"""/api/understand with the optional `contact` sent by the app."""
import pytest

from app.schemas.understand import UnderstandRequestDTO


def run(deps, text, contact=None):
    return deps.get_understand_service().handle(UnderstandRequestDTO(text=text, language="hinglish", contact=contact))


def test_contact_from_app_message_after(deps):
    r = run(deps, "Priya ko bolo ki main kal subah aaunga", contact="Priya")
    assert (r.intent, r.contact_name, r.contact_source, r.message) == (
        "message", "Priya", "app", "main kal subah aaunga")


def test_contact_from_app_message_before(deps):
    r = run(deps, "main kal aaunga Priya ko bata do", contact="Priya")
    assert r.intent == "message" and r.message == "main kal aaunga" and r.contact_name == "Priya"


def test_contact_name_with_two_words(deps):
    r = run(deps, "Sharma ji ko call karo", contact="Sharma ji")
    assert (r.intent, r.contact_name, r.contact_source) == ("call", "Sharma ji", "app")


def test_contact_not_starting_with_ko(deps):
    # no 'ko' at all: rules alone could not separate the name; the app's contact can
    r = run(deps, "message bhejo Priya main ghar pahunch gaya", contact="Priya")
    assert r.contact_name == "Priya" and r.message == "main ghar pahunch gaya"


def test_contact_in_devanagari(deps):
    r = run(deps, "प्रिया को बोलो कि मैं कल आऊंगा", contact="प्रिया")
    assert r.contact_name == "प्रिया" and r.message == "मैं कल आऊंगा" and r.contact_source == "app"


def test_message_missing_with_contact(deps):
    r = run(deps, "Priya ko message bhejo", contact="Priya")
    assert r.needs == "message" and r.contact_name == "Priya"


@pytest.mark.parametrize("contact", [None, "", "   "])
def test_contact_optional(deps, contact):
    r = run(deps, "Priya ko bolo ki main kal aaunga", contact=contact)
    assert r.contact_source == "text" and r.contact_name == "priya"


def test_contact_not_in_text_is_ignored(deps):
    r = run(deps, "Priya ko bolo ki main kal aaunga", contact="Rahul")
    assert r.contact_source == "text" and r.contact_name == "priya"


def test_contact_ignored_for_non_contact_intent(deps):
    r = run(deps, "Priya ke pasand ke bhajan lagao", contact="Priya")
    assert r.intent == "youtube" and r.contact_name is None and r.contact_source is None


def test_contact_masked_not_removed(deps):
    svc = deps.get_understand_service()
    tokens = deps.get_text_processor().tokenize("Sharma ji ko bolo ki main kal aaunga")
    span = svc.locate_contact(tokens, "Sharma ji")
    assert span == (0, 2)
    assert svc.mask_contact(tokens, span) == "vyakti ko bolo ki main kal aaunga"


def test_contact_name_cannot_sway_intent(deps):
    # A contact literally named "Bhajan" must not turn a call into YouTube.
    svc = deps.get_understand_service()
    assert svc.recognize_intent("Bhajan ko phone lagao", contact="Bhajan").intent == "call"


def test_api_accepts_contact(client):
    r = client.post("/api/understand", json={"text": "Rahul ko phone lagao", "language": "hinglish",
                                             "contact": "Rahul"})
    assert r.status_code == 200 and r.json()["contact_source"] == "app"


def test_intent_examples_are_plain_sentences(deps):
    # A line starting with {contact} must be quoted in YAML, or it is read as a dict.
    examples = deps.get_data_loader().load("intent_examples.yaml")
    bad = [(k, x) for k, v in examples.items() for x in v if not isinstance(x, str)]
    assert not bad, f"quote these lines in intent_examples.yaml: {bad}"
