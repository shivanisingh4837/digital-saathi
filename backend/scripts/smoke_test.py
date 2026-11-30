"""Check a running backend end to end, the way the app will use it.

    python scripts/smoke_test.py                                   # http://localhost:8000
    python scripts/smoke_test.py https://digital-saathi-xxxx.a.run.app
    python scripts/smoke_test.py https://digital-saathi.onrender.com --keywords   # Render free plan

The API key is read from SAATHI_API_KEY, else the first key in ../.secrets/api_keys.

Only the standard library is used, so it runs anywhere. Exit code 0 = everything passed.
Run it right before submitting and again a few minutes before judging."""
from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request

_ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
BASE = (_ARGS[0] if _ARGS else "http://localhost:8000").rstrip("/")
EXPECTED_MODE = "keywords" if "--keywords" in sys.argv else "embeddings"
SLOW_MS = 1500


def _api_key() -> str:
    if os.getenv("SAATHI_API_KEY"):
        return os.environ["SAATHI_API_KEY"]
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".secrets", "api_keys")
    try:
        with open(path, encoding="utf-8") as fh:
            return fh.read().strip().split(",")[0]
    except OSError:
        return ""


API_KEY = _api_key()

CHECKS = [
    # (name, method, path, body, expected subset of the JSON reply, expected HTTP status)
    ("health, intent mode", "GET", "/api/health", None, {"intent_mode": EXPECTED_MODE}, 200),
    ("message to Priya", "POST", "/api/understand",
     {"text": "Priya ko bolo ki main aa raha hoon", "language": "hinglish", "contact": "Priya"},
     {"intent": "message", "contact_name": "Priya", "message": "main aa raha hoon"}, 200),
    ("call, Devanagari", "POST", "/api/understand",
     {"text": "राहुल को फोन लगाओ", "language": "hindi", "contact": "राहुल"}, {"intent": "call"}, 200),
    ("search weather", "POST", "/api/understand",
     {"text": "aaj ka mausam btao", "language": "hinglish"}, {"intent": "search", "query": "aaj ka mausam"}, 200),
    ("youtube", "POST", "/api/understand",
     {"text": "Kishore Kumar ke purane gaane sunao", "language": "hinglish"}, {"intent": "youtube"}, 200),
    ("maps", "POST", "/api/understand",
     {"text": "mandir kaise jaun", "language": "hinglish"}, {"intent": "maps"}, 200),
    ("add contact", "POST", "/api/understand",
     {"text": "mujhe ek 9876543210 ka contact add krna h", "language": "hinglish"}, {"intent": "add_contact"}, 200),
    ("not a command", "POST", "/api/understand",
     {"text": "dawai ka time ho gaya", "language": "hinglish"}, {"intent": "unknown"}, 200),
    ("money blocked", "POST", "/api/understand",
     {"text": "bank wale ko OTP bata do", "language": "hinglish"}, {"intent": "money_blocked", "suggest_alert": True}, 200),
    ("text allowed", "POST", "/api/scam-check",
     {"text": "Papa main kal subah 9 baje aaungi", "output_text_lang": "hinglish"}, {"allowed": True}, 200),
    ("text not allowed", "POST", "/api/scam-check",
     {"text": "abe oye kamine", "output_text_lang": "hi"}, {"allowed": False}, 200),
    ("contact, spoken digits", "POST", "/api/contact/parse",
     {"text": "Sharma ji ka number jodo nau aath saat chhe paanch chaar teen do ek shunya"},
     {"valid": True, "name": "Sharma Ji", "phone_e164": "+919876543210"}, 200),
    ("contact, guessed country", "POST", "/api/contact/parse",
     {"text": "moniya ka number add krdo 5677886777"}, {"valid": True, "country": "US", "country_guessed": True}, 200),
    ("lesson + official video", "POST", "/api/ask",
     {"question": "WhatsApp pe photo kaise bhejte hain?", "output_text_lang": "hinglish"},
     {"kind": "saathi_lesson", "task": "send_photo"}, 200),
    ("phone setting: wifi on", "POST", "/api/ask",
     {"question": "wifi kaise chalu karte hain", "output_text_lang": "hinglish",
      "device": {"manufacturer": "samsung", "model": "SM-A155F", "android_version": "14"}},
     {"kind": "phone_setting", "task": "wifi", "action": "on",
      "open_settings": "android.settings.panel.action.WIFI"}, 200),
    ("app how-to: whatsapp block", "POST", "/api/ask",
     {"question": "WhatsApp pe kisi ko block kaise karte hain", "output_text_lang": "en"},
     {"kind": "app_howto", "task": "whatsapp_block"}, 200),
    ("money question blocked", "POST", "/api/ask",
     {"question": "UPI se paise kaise bhejte hain", "output_text_lang": "hinglish"},
     {"kind": "money_blocked", "suggest_alert": True}, 200),
    ("error: empty text", "POST", "/api/understand", {"text": "", "language": "hinglish"},
     {"error": "invalid_input", "field": "text"}, 400),
]
if API_KEY:   # the key must be required: a call without it is refused
    CHECKS.append(("no key -> 401", "POST", "/api/understand",
                   {"text": "Priya ko call karo", "language": "hinglish"}, {"error": "unauthorized"}, 401))


def call(method: str, path: str, body: dict | None, key: str = "") -> tuple[int, dict, float]:
    data = json.dumps(body).encode() if body is not None else None
    headers = {"Content-Type": "application/json"}
    if key:
        headers["X-API-Key"] = key
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=headers)
    start = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            status, raw = resp.status, resp.read()
    except urllib.error.HTTPError as err:
        status, raw = err.code, err.read()
    ms = (time.perf_counter() - start) * 1000
    try:
        return status, json.loads(raw or b"{}"), ms
    except json.JSONDecodeError:
        return status, {"_raw": raw[:200].decode(errors="replace")}, ms


def main() -> int:
    print(f"Smoke test: {BASE}  (API key: {'yes' if API_KEY else 'none'})\n")
    failures = 0
    for name, method, path, body, expected, want_status in CHECKS:
        try:
            status, reply, ms = call(method, path, body, "" if name.startswith("no key") else API_KEY)
        except Exception as exc:   # server down, DNS, TLS ...
            print(f"FAIL  {name:<26} cannot reach server: {exc}")
            failures += 1
            continue
        wrong = {k: reply.get(k) for k, v in expected.items() if reply.get(k) != v}
        ok = status == want_status and not wrong
        slow = "  (slow)" if ms > SLOW_MS else ""
        print(f"{'ok  ' if ok else 'FAIL'}  {name:<26} {status}  {ms:6.0f} ms{slow}")
        if not ok:
            failures += 1
            print(f"      expected {expected} (HTTP {want_status}), got {wrong or reply} (HTTP {status})")
    print()
    print("ALL PASSED" if not failures else f"{failures} FAILED")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
