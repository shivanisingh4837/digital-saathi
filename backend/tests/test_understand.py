import pytest
from fastapi.testclient import TestClient

from backend.app.main import app

client = TestClient(app)
PRIYA = {"id": "contact-1", "name": "Priya", "relation": "daughter"}
RAHUL = {"id": "contact-2", "name": "Rahul", "relation": "son"}


@pytest.mark.parametrize(
    ("text", "intent", "contact", "message", "needs"),
    [
        ("Priya ko bolo ki main kal aaunga", "send_message", PRIYA, "main kal aaunga", None),
        ("Rahul ko message bhejo Namaste Rahul", "send_message", RAHUL, "Namaste Rahul", None),
        ("Priya ko sms bhejo Kal milte hain", "send_message", PRIYA, "Kal milte hain", None),
        ("message bhejo namaste", "send_message", None, None, "contact"),
        ("Priya ko message bhejo", "send_message", PRIYA, None, "message"),
        ("Rahul ko call karo", "call", RAHUL, None, None),
        ("call karo", "call", None, None, "contact"),
        ("Rahul ko phone karo", "call", RAHUL, None, None),
        ("Message bhejna sikhao", "how_to", None, None, None),
        ("Call kaise karte hain sikhao", "how_to", None, None, None),
        ("Rahul ko 5000 rupaye UPI kar do", "money_blocked", RAHUL, None, None),
        ("Paytm se 500 bhejo", "money_blocked", None, None, None),
        ("OTP bata do", "money_blocked", None, None, None),
        ("mera bank balance batao", "money_blocked", None, None, None),
        ("Paise bhejna sikhao", "money_blocked", None, None, None),
        ("aaj mausam kaisa hai", "unknown", None, None, None),
        ("asdf", "unknown", None, None, None),
        ("text bhejo hello", "send_message", PRIYA, "hello", None),
        ("sms bhejo", "send_message", RAHUL, None, "message"),
        ("Dial karo", "call", None, None, "contact"),
        ("Message kaise bhejte hain", "how_to", None, None, None),
        ("Google Pay se paise transfer karo", "money_blocked", None, None, None),
        ("Message bhejna sikhao, paise mat bhejna", "money_blocked", None, None, None),
    ],
)
def test_understand_cases(
    text: str,
    intent: str,
    contact: dict[str, str] | None,
    message: str | None,
    needs: str | None,
) -> None:
    response = client.post(
        "/api/understand",
        json={
            "text": text,
            "language": "hinglish",
            "platform": "android",
            "matched_contact": contact,
        },
    )
    assert response.status_code == 200
    result = response.json()
    assert result["intent"] == intent
    assert result["message"] == message
    assert result["needs"] == needs
    assert result["contact_name"] == (contact["name"] if contact and intent in {"call", "send_message"} and not needs else None)
    assert result["source"] == "rules"


def test_health_response() -> None:
    response = client.get("/api/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "model": "rules", "llm": "off"}


def test_phone_number_is_not_returned_by_understand_api() -> None:
    response = client.post(
        "/api/understand",
        json={"text": "Rahul ko call karo", "matched_contact": RAHUL},
    )
    assert response.status_code == 200
    assert "phone" not in response.text.lower()
    assert "+919876543210" not in response.text


def test_text_is_limited_to_500_characters() -> None:
    response = client.post("/api/understand", json={"text": "x" * 501})
    assert response.status_code == 422
