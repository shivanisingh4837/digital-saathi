import pytest

from app.schemas.enums import Intent


@pytest.mark.parametrize("text,intent", [
    ("Priya ko bolo ki main kal subah aaunga", Intent.MESSAGE),
    ("प्रिया को बोलो कि मैं कल आऊंगा", Intent.MESSAGE),
    ("Priya ko bolo ki call kare", Intent.MESSAGE),
    ("Rahul ko call karo", Intent.CALL),
    ("राहुल को फोन लगाओ", Intent.CALL),
    ("beti ko video call karo", Intent.VIDEO_CALL),
    ("beta ko photo bhejo", Intent.SEND_PHOTO),
    ("प्रिया को आवाज़ भेजो", Intent.SEND_VOICE),
    ("bhajan lagao", Intent.YOUTUBE),
    ("aaj ka mausam kya hai", Intent.SEARCH),
    ("Hanuman mandir ka rasta batao", Intent.MAPS),
    ("ye message padh ke sunao", Intent.READ_ALOUD),
    ("ye message sahi hai kya", Intent.SCAM_CHECK),
    ("Sharma ji ka number jodo", Intent.ADD_CONTACT),
    ("WhatsApp pe photo kaise bhejte hain", Intent.HOW_TO),
    ("xyz abc", Intent.UNKNOWN),
])
def test_keyword_intents(deps, tok, text, intent):
    assert deps.get_understand_service().recognize_intent(text).intent == intent


import pytest as _pytest


@_pytest.mark.parametrize("text", [
    "mujhe ek 56789027 ka contact add krna h",
    "mujhe ek 9876543210 ka contact add karna hai",
    "naya contact add karo",
    "contact save krna h",
    "Priya ka number save kr do",
])
def test_add_contact_phrasings(client, text):
    r = client.post("/api/understand", json={"text": text, "language": "hinglish", "contact": "Priya"}).json()
    assert r["intent"] == "add_contact", r


def test_contact_not_in_sentence_is_ignored(client):
    r = client.post("/api/understand", json={"text": "mujhe ek 56789027 ka contact add krna h",
                                             "language": "hinglish", "contact": "Priya"}).json()
    assert r["contact_name"] is None and r["contact_source"] is None


def test_money_guard_still_sees_real_digits(client):
    r = client.post("/api/understand", json={"text": "Rahul ko 5000 rupaye UPI kar do", "language": "hinglish"}).json()
    assert r["intent"] == "money_blocked"
