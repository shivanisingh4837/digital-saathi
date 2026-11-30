"""Blocks requests to PAY or SHARE money / OTP / bank details.
Runs before intent detection and never depends on a model."""
from __future__ import annotations

import re

from app.utils.keyword_matcher import KeywordMatcher
from app.schemas.enums import AlertReason, MoneyKind
from app.domain.models import MoneyBlock, Tokens

_CODE = re.compile(r"^\d{4,8}$")


class MoneyGuard:
    def __init__(self, words: dict[str, list[str]], matcher: KeywordMatcher):
        self.w = words
        self.m = matcher

    def check(self, tokens: Tokens) -> MoneyBlock | None:
        t = tokens.norm

        hit = self.m.find(t, self.w.get("bank_phrases", []))
        if hit:
            return MoneyBlock(MoneyKind.BANK_DETAILS, hit[0], AlertReason.BANK_DETAILS)

        app = self.m.find(t, self.w.get("payment_apps", []))
        if app and self.m.contains(t, self.w.get("app_verbs", []) + self.w.get("send_verbs", [])):
            return MoneyBlock(MoneyKind.PAYMENT_APP, app[0], AlertReason.PAYMENT_APP)

        otp = self.m.find(t, self.w.get("otp_words", []))
        if otp:
            has_code = any(_CODE.match(tok) for tok in t)
            if has_code or self.m.contains(t, self.w.get("share_verbs", [])):
                return MoneyBlock(MoneyKind.OTP_SHARE, self._span(tokens, otp[1]), AlertReason.OTP_SHARE)

        money = self.m.find(t, self.w.get("money_nouns", []))
        has_amount = any(tok.isdigit() for tok in t) or "₹" in tokens.text
        if (money or has_amount) and self.m.contains(t, self.w.get("send_verbs", [])):
            if money or self.m.contains(t, self.w.get("amount_words", [])):
                idx = money[1] if money else 0
                return MoneyBlock(MoneyKind.SEND_MONEY, self._span(tokens, max(0, idx - 1)),
                                  AlertReason.MONEY_REQUEST)
        return None

    def check_topic(self, tokens: Tokens) -> MoneyBlock | None:
        """Stricter, for /api/ask: Saathi never TEACHES money tasks, so any money, OTP, bank or
        payment-app topic is blocked, even as a question ("UPI se paise kaise bhejte hain").
        Bare "pin" / "code" are skipped here (pin code, QR code) unless check() catches them."""
        block = self.check(tokens)
        if block is not None:
            return block
        t = tokens.norm
        for key, kind, reason in (
                ("bank_phrases", MoneyKind.BANK_DETAILS, AlertReason.BANK_DETAILS),
                ("payment_apps", MoneyKind.PAYMENT_APP, AlertReason.PAYMENT_APP),
                ("otp_words", MoneyKind.OTP_SHARE, AlertReason.OTP_SHARE),
                ("money_nouns", MoneyKind.SEND_MONEY, AlertReason.MONEY_REQUEST)):
            words = [w for w in self.w.get(key, []) if w not in {"pin", "code"}]
            hit = self.m.find(t, words)
            if hit:
                return MoneyBlock(kind, hit[0], reason)
        return None

    @staticmethod
    def _span(tokens: Tokens, start: int, width: int = 5) -> str:
        return tokens.norm_slice(start, start + width)
