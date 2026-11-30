"""End-to-end through HTTP: DTO validation, routes, error shape."""


def test_health(client):
    body = client.get("/api/health").json()
    assert body["status"] == "ok" and body["llm"] == "off" and body["intent_mode"] == "keywords"


def test_understand(client):
    r = client.post("/api/understand", json={"text": "Priya ko bolo ki main kal aaunga", "language": "hinglish"})
    assert r.status_code == 200 and r.json()["intent"] == "message"


def test_rejects_unknown_fields(client):
    r = client.post("/api/understand", json={"text": "hi", "language": "hinglish", "contacts": []})
    assert r.status_code == 422
    assert r.json()["error"] == "validation_error" and r.json()["field"] == "contacts"


def test_empty_text_is_400(client):
    r = client.post("/api/understand", json={"text": "   ", "language": "hinglish"})
    assert r.status_code == 400
    assert r.json() == {"error": "invalid_input", "detail": "text is required", "field": "text"}


def test_empty_language_is_400(client):
    r = client.post("/api/understand", json={"text": "Rahul ko call karo", "language": ""})
    assert r.status_code == 400
    assert r.json() == {"error": "invalid_input", "detail": "language is required", "field": "language"}


def test_missing_language_is_422(client):
    r = client.post("/api/understand", json={"text": "Rahul ko call karo"})
    assert r.status_code == 422 and r.json()["field"] == "language"


def test_errors_have_no_user_text(client):
    r = client.post("/api/understand", json={"text": "", "language": "hinglish"})
    assert set(r.json()) == {"error", "detail", "field"}


def test_scam_contact_ask(client):
    ok = client.post("/api/scam-check", json={"text": "Papa main aaungi", "output_text_lang": "en"})
    assert ok.json() == {"text": "Papa main aaungi", "allowed": True, "reason_text": None}
    bad = client.post("/api/scam-check", json={"text": "abe oye kamine", "output_text_lang": "hinglish"}).json()
    assert bad == {"text": "abe oye kamine", "allowed": False,
                   "reason_text": "Yeh text add nahi ho saka kyunki isme gaali-galoch hai."}
    assert client.post("/api/scam-check", json={"text": "", "output_text_lang": "en"}).json()["field"] == "text"
    lang_err = client.post("/api/scam-check", json={"text": "hi", "output_text_lang": "tamil"})
    assert lang_err.status_code == 400 and lang_err.json()["error"] == "unsupported_value"
    assert client.post("/api/scam-check", json={"text": "hi"}).status_code == 422          # lang missing
    assert client.post("/api/scam-check", json={"text": "hi", "output_text_lang": "en",
                                                "mode": "check"}).status_code == 422
    assert client.post("/api/contact/parse", json={"text": "Ram ka number 9876543210"}).json()["valid"]
    assert client.post("/api/ask", json={"question": "video call kaise karte hain", "output_text_lang": "hinglish"}).json()["task"] == "video_call"


def test_main_screen(client):
    r = client.get("/")
    assert r.status_code == 200 and "Digital Saathi" in r.text


def test_dependency_override():
    """Any provider can be replaced in tests, the standard FastAPI way."""
    from fastapi.testclient import TestClient

    from app.core.dependencies import get_understand_service
    from app.main import create_app
    from app.schemas.enums import Intent, Source
    from app.schemas.understand import UnderstandResponseDTO

    class FakeService:
        def handle(self, _body):
            return UnderstandResponseDTO(intent=Intent.CALL, confidence=0.5, source=Source.RULES)

    app = create_app()
    app.dependency_overrides[get_understand_service] = lambda: FakeService()
    r = TestClient(app).post("/api/understand", json={"text": "anything", "language": "hinglish"})
    assert r.json()["intent"] == "call"


def test_no_spoken_text_in_any_response(client):
    """The old say_hi field is gone from every endpoint."""
    calls = [("/api/understand", {"text": "Priya ko message bhejo", "language": "hinglish"}),
             ("/api/understand", {"text": "OTP bata do", "language": "hinglish"}),
             ("/api/scam-check", {"text": "KYC update karo bit.ly/x", "output_text_lang": "en"}),
             ("/api/contact/parse", {"text": "Sharma ji ka number jodo 9876543210"}),
             ("/api/ask", {"question": "photo kaise bhejte hain", "output_text_lang": "en"})]
    for url, body in calls:
        r = client.post(url, json=body)
        assert r.status_code == 200, (url, r.text)
        assert "say_hi" not in r.text and "user_message" not in r.text, url


import pytest as _pytest


@_pytest.mark.parametrize("question,lesson", [
    ("WhatsApp pe photo kaise bhejte hain?", "send_photo"),
    ("WhatsApp pe message kaise bhejte hain?", "send_message"),
    ("WhatsApp pe voice message kaise bhejte hain?", "send_voice"),
    ("video call kaise karte hain", "video_call"),
    ("YouTube pe bhajan kaise lagate hain", "youtube"),
])
def test_lesson_picks_the_action_not_the_app(client, question, lesson):
    assert client.post("/api/ask", json={"question": question, "output_text_lang": "hinglish"}).json()["task"] == lesson
