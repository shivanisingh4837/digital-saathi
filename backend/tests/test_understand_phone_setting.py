"""/api/understand: phone settings ("wifi chalu karo") -> intent phone_setting + screen to open."""
import pytest

BODY = {"language": "hinglish"}


def understand(client, text, contact=None):
    body = {**BODY, "text": text}
    if contact:
        body["contact"] = contact
    return client.post("/api/understand", json=body).json()


@pytest.mark.parametrize("text,setting,action,panel", [
    ("wifi chalu kro", "wifi", "on", "android.settings.panel.action.WIFI"),
    ("wifi band kar do", "wifi", "off", "android.settings.panel.action.WIFI"),
    ("bluetooth on karo", "bluetooth", "on", "android.settings.BLUETOOTH_SETTINGS"),
    ("phone ki awaaz badhao", "volume", "up", "android.settings.panel.action.VOLUME"),
    ("awaaz kam karo", "volume", "down", "android.settings.panel.action.VOLUME"),
    ("torch jalao", "torch", "on", None),
    ("mobile data band karo", "mobile_data", "off", "android.settings.panel.action.INTERNET_CONNECTIVITY"),
    ("वाईफाई चालू करो", "wifi", "on", "android.settings.panel.action.WIFI"),
])
def test_phone_setting_intent(client, text, setting, action, panel):
    r = understand(client, text)
    assert (r["intent"], r["setting"], r["action"], r["open_settings"]) == ("phone_setting", setting, action, panel)


def test_message_to_contact_mentioning_wifi_stays_a_message(client):
    r = understand(client, "Priya ko bolo ki wifi chalu kar de", contact="Priya")
    assert r["intent"] == "message" and r["message"] == "wifi chalu kar de" and r["setting"] is None


def test_voice_note_to_contact_is_not_volume(client):
    assert understand(client, "Priya ko awaaz bhejo", contact="Priya")["intent"] == "send_voice"


def test_other_intents_have_no_setting_fields(client):
    r = understand(client, "bhajan lagao")
    assert r["intent"] == "youtube" and r["setting"] is None and r["open_settings"] is None


def test_money_guard_still_first(client):
    assert understand(client, "wifi ka bill 500 rupaye bhej do")["intent"] == "money_blocked"
