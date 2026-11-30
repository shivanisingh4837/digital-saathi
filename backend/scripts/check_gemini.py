"""Check the Gemini key and model before deploying.

    GEMINI_API_KEY=$(cat ../.secrets/gemini_api_key) python3 scripts/check_gemini.py
    GEMINI_MODEL=<name> ...   to try another model

Makes one real call ("Wi-Fi on, Samsung, Android 14") and prints the steps. If the model
name is wrong, lists the Flash models this key can use. Standard library only."""
from __future__ import annotations

import json
import os
import sys
import urllib.request

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
os.environ.setdefault("INTENT_BACKEND", "keywords")

from app.core.dependencies import get_ai_step_writer, get_gemini_client  # noqa: E402
from app.domain.ai_steps import Device  # noqa: E402
from app.domain.phone_settings import SettingMatch  # noqa: E402


def main() -> int:
    client = get_gemini_client()
    if not client.ready:
        print("GEMINI_API_KEY is not set.")
        return 1
    print(f"model: {client.model}")
    steps, _ = get_ai_step_writer().steps(SettingMatch("wifi", "on", "android.settings.panel.action.WIFI"),
                                          Device.from_raw("samsung", "SM-A155F", "14"), "hinglish")
    if steps:
        print("OK, Gemini answered:")
        for i, s in enumerate(steps, 1):
            print(f"  {i}. {s}")
        return 0
    print("No usable answer. Models this key can use (pick one, set GEMINI_MODEL):")
    req = urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models?pageSize=200",
                                 headers={"x-goog-api-key": client.api_key})
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            models = json.loads(resp.read()).get("models", [])
        for m in models:
            if "generateContent" in m.get("supportedGenerationMethods", []) and "flash" in m["name"]:
                print("  ", m["name"].removeprefix("models/"))
    except Exception as exc:
        print(f"  could not list models: {exc}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
