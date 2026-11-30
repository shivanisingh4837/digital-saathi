from ..common.text import TextNormalizer
from ..schemas import UnderstandRequest
from .intent import IntentClassifier
from .money_guard import MoneyGuard
from .slots import MessageExtractor


class UnderstandService:
    UNKNOWN_LINE = "Maaf kijiye, phir se boliye. Jaise: 'Rahul ko call karo' ya 'Priya ko bolo ki main kal aaunga'."

    def __init__(self) -> None:
        self.normalizer = TextNormalizer()
        self.money_guard = MoneyGuard()
        self.intent_classifier = IntentClassifier()

    def understand(self, request: UnderstandRequest) -> dict[str, object | None]:
        original_text = request.text.strip()
        normalized = self.normalizer.normalize(original_text)

        # Money/OTP protection always takes priority over every other intent.
        blocked = self.money_guard.check(normalized)
        if blocked:
            return self._result(
                "money_blocked",
                **blocked,
                suggest_alert=True,
                reason="money_or_otp_request",
            )

        intent = self.intent_classifier.classify(normalized)
        if intent == "how_to":
            lesson = "call" if self.intent_classifier.contains(normalized, "call") else "send_message"
            return self._result("how_to", lesson=lesson)
        if intent == "call":
            return self._with_contact("call", request)
        if intent == "send_message":
            result = self._with_contact("send_message", request)
            if result["needs"] == "contact":
                return result
            message = MessageExtractor.extract(original_text)
            if message is None:
                result["contact_name"] = None
                result["needs"] = "message"
                result["say_hi"] = "Kya sandesh bhejna hai?"
            else:
                result["message"] = message
            return result
        return self._result("unknown", say_hi=self.UNKNOWN_LINE)

    def _with_contact(self, intent: str, request: UnderstandRequest) -> dict[str, object | None]:
        contact = request.matched_contact
        if contact is None:
            prompt = "Kisko phone karna hai?" if intent == "call" else "Kisko sandesh bhejna hai?"
            return self._result(intent, needs="contact", say_hi=prompt)
        return self._result(intent, contact_name=contact.name)

    @staticmethod
    def _result(intent: str, **values: object | None) -> dict[str, object | None]:
        result: dict[str, object | None] = {
            "intent": intent,
            "contact_name": None,
            "message": None,
            "needs": None,
            "lesson": None,
            "setting": None,
            "setting_action": None,
            "money_kind": None,
            "matched": None,
            "suggest_alert": False,
            "reason": None,
            "say_hi": None,
            "confidence": 1.0,
            "source": "rules",
        }
        result.update(values)
        return result
