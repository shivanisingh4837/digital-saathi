"""Minimal Gemini API client (Google AI Studio key), standard library only.

Returns parsed JSON from the model, or None on ANY problem (no key, timeout, quota, bad
output), so callers always have a fallback. The key goes in a header, never in the URL or logs."""
from __future__ import annotations

import json
import logging
import urllib.error
import urllib.request

log = logging.getLogger(__name__)

_URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"


class GeminiClient:
    def __init__(self, api_key: str, model: str, timeout_s: float = 8.0):
        self.api_key = api_key
        self.model = model
        self.timeout_s = timeout_s

    @property
    def ready(self) -> bool:
        return bool(self.api_key and self.model)

    def generate_json(self, system: str, prompt: str, schema: dict, max_tokens: int = 1024) -> dict | None:
        if not self.ready:
            return None
        body = {
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": [{"role": "user", "parts": [{"text": prompt}]}],
            "generationConfig": {
                "temperature": 0.2,
                "maxOutputTokens": max_tokens,
                "responseMimeType": "application/json",
                "responseSchema": schema,
            },
        }
        req = urllib.request.Request(
            _URL.format(model=self.model), data=json.dumps(body).encode(), method="POST",
            headers={"Content-Type": "application/json", "x-goog-api-key": self.api_key})
        try:
            with urllib.request.urlopen(req, timeout=self.timeout_s) as resp:
                data = json.loads(resp.read())
        except urllib.error.HTTPError as err:
            log.warning("gemini: HTTP %s (%s)", err.code, _short(err.read()))
            return None
        except Exception as exc:          # timeout, DNS, TLS ...
            log.warning("gemini: request failed (%s)", type(exc).__name__)
            return None
        return _parse(data)


def _parse(data: dict) -> dict | None:
    try:
        parts = data["candidates"][0]["content"]["parts"]
        text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
        return json.loads(text)
    except (KeyError, IndexError, TypeError, json.JSONDecodeError):
        reason = (data.get("candidates") or [{}])[0].get("finishReason") if isinstance(data, dict) else None
        log.warning("gemini: unusable response (finishReason=%s)", reason)
        return None


def _short(raw: bytes) -> str:
    try:
        return json.loads(raw)["error"]["status"]
    except Exception:
        return raw[:80].decode(errors="replace")
