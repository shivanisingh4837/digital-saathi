"""Phone-setting steps written by Gemini for the elder's own phone, cached for 24 hours.

Privacy: the AI gets ONLY the setting, the action, the phone (brand, model, Android version)
and the language, e.g. "Wi-Fi, turn it ON, Samsung SM-A155F, Android 14, Hinglish". Never the
elder's words, names, contacts or numbers. Device fields are cleaned before they reach the
prompt so a client cannot slip instructions in through them."""
from __future__ import annotations

import logging
import re
from dataclasses import dataclass

from app.domain.phone_settings import PhoneSettings, SettingMatch
from app.utils.gemini_client import GeminiClient
from app.utils.ttl_cache import TTLCache

log = logging.getLogger(__name__)

_SAFE = re.compile(r"[^A-Za-z0-9 ._+()\-]")
_LEADING_NUMBER = re.compile(r"^\s*(step\s*)?\d+\s*[.):\-]\s*", re.IGNORECASE)
_BRAND_ALIASES = {"redmi": "xiaomi", "poco": "xiaomi", "mi": "xiaomi", "iqoo": "vivo",
                  "oneplus": "oneplus", "one plus": "oneplus", "google": "google pixel"}

_SYSTEM = (
    "You write phone instructions for elderly people in India who are new to smartphones.\n"
    "Rules:\n"
    "- 2 to 5 steps. Each step is ONE short, simple sentence (at most 15 words).\n"
    "- Say exactly what to tap, using the button and menu names as they appear on that phone.\n"
    "- Prefer the quickest way (quick settings / the screen already open).\n"
    "- If you are not sure of a menu name on that phone, use the standard Android name instead.\n"
    "- No technical words. No links, apps to install, passwords, payments or accounts.\n"
    "- Never refer to the user by name. Return only the steps."
)
_SCHEMA = {"type": "OBJECT",
           "properties": {"steps": {"type": "ARRAY", "items": {"type": "STRING"}}},
           "required": ["steps"]}


@dataclass(frozen=True)
class Device:
    brand: str            # normalized: "samsung", "xiaomi", "android" when unknown
    model: str
    android: str          # major version, e.g. "14", "" when unknown

    @classmethod
    def from_raw(cls, manufacturer: str | None, model: str | None, android_version: str | None) -> "Device":
        brand = _clean(manufacturer).lower() or "android"
        brand = _BRAND_ALIASES.get(brand, brand)
        major = re.match(r"\d{1,2}", (android_version or "").strip())
        return cls(brand=brand, model=_clean(model)[:40], android=major.group(0) if major else "")

    def describe(self) -> str:
        parts = [self.brand.title()]
        if self.model:
            parts.append(self.model)
        parts.append(f"Android {self.android}" if self.android else "Android (version unknown)")
        return ", ".join(parts)


def _clean(value: str | None) -> str:
    return _SAFE.sub("", (value or "").strip())[:40].strip()


class AIStepWriter:
    def __init__(self, gemini: GeminiClient, settings: PhoneSettings, cache: TTLCache,
                 ai_language_names: dict[str, str]):
        self.gemini = gemini
        self.settings = settings
        self.cache = cache
        self.lang_names = ai_language_names

    def steps(self, match: SettingMatch, device: Device, lang: str) -> tuple[list[str] | None, bool]:
        """(steps or None, came_from_cache). None = no AI / AI failed -> caller falls back."""
        key = ("steps", match.setting, match.action, device.brand, device.android, lang)
        cached = self.cache.get(key)
        if cached is not None:
            log.info("ask: steps from cache (%s/%s, %s)", match.setting, match.action, device.brand)
            return cached, True
        if not self.gemini.ready:
            log.info("ask: no Gemini key, steps not generated")
            return None, False

        start = ("The Saathi app has ALREADY opened the phone's settings screen for this. Start from that screen."
                 if match.panel else "Start from the phone's home screen.")
        prompt = (f"Phone: {device.describe()}.\n"
                  f"Task: {self.settings.name(match.setting, 'en')}: {self.settings.ai_actions[match.action]}.\n"
                  f"{start}\n"
                  f"Write the steps in {self.lang_names.get(lang, 'simple English')}.")
        result = self.gemini.generate_json(_SYSTEM, prompt, _SCHEMA)
        steps = _valid_steps(result)
        if steps is None:
            log.warning("ask: AI steps unusable, falling back")
            return None, False
        self.cache.set(key, steps)          # only good answers are cached
        log.info("ask: AI steps generated (%s/%s, %s, %d steps)", match.setting, match.action, device.brand, len(steps))
        return steps, False


def _valid_steps(result: dict | None) -> list[str] | None:
    if not isinstance(result, dict) or not isinstance(result.get("steps"), list):
        return None
    steps = []
    for raw in result["steps"]:
        if not isinstance(raw, str):
            return None
        step = _LEADING_NUMBER.sub("", raw).strip()
        if not step:
            continue
        if len(step) > 220 or "http" in step.lower() or "www." in step.lower():
            return None
        steps.append(step)
    return steps if 1 <= len(steps) <= 6 else None
