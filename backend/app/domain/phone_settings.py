"""Which phone setting a sentence is about (wifi, volume, ...) and what to do (on/off/up/down).
Shared by /api/understand (intent phone_setting) and /api/ask. Data: data/phone_settings.yaml."""
from __future__ import annotations

from dataclasses import dataclass

from app.domain.models import Tokens
from app.utils.keyword_matcher import KeywordMatcher


@dataclass(frozen=True)
class SettingMatch:
    setting: str
    action: str           # on | off | up | down | open
    panel: str | None     # Android settings action the app opens, or None


class PhoneSettings:
    def __init__(self, data: dict, matcher: KeywordMatcher):
        self.settings: dict[str, dict] = data["settings"]
        self.action_words: dict[str, list[str]] = data["action_words"]
        self.titles: dict[str, dict[str, str]] = data["titles"]
        self.ai_actions: dict[str, str] = data["ai_actions"]
        self.m = matcher

    def detect(self, tokens: Tokens) -> SettingMatch | None:
        best: tuple[int, str] | None = None
        for name, cfg in self.settings.items():
            hit = self.m.find(tokens.norm, cfg["keywords"])
            if hit:
                length = len(hit[0].split())
                if best is None or length > best[0]:
                    best = (length, name)
        if best is None:
            return None
        name = best[1]
        cfg = self.settings[name]
        return SettingMatch(setting=name, action=self._action(tokens, cfg["actions"]), panel=cfg.get("panel"))

    def _action(self, tokens: Tokens, allowed: list[str]) -> str:
        for action, words in self.action_words.items():      # yaml order: off before on, ...
            if action in allowed and self.m.contains(tokens.norm, words):
                return action
        return "open"

    def name(self, setting: str, lang: str) -> str:
        names = self.settings[setting]["names"]
        return names.get(lang) or names["en"]

    def title(self, match: SettingMatch, lang: str) -> str:
        return self.titles[lang][match.action].format(name=self.name(match.setting, lang))
