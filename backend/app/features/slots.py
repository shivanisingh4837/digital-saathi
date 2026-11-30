import re


class MessageExtractor:
    @staticmethod
    def extract(original_text: str) -> str | None:
        """Return the message substring from the original, preserving its words."""
        marker = re.compile(
            r"\b(?:bolo(?:\s+ki)?|likho(?:\s+ki)?|message\s+bhejo|sms\s+bhejo|text\s+bhejo)\b\s*[:,-]?\s*",
            re.IGNORECASE,
        )
        matches = list(marker.finditer(original_text))
        if not matches:
            return None
        message = original_text[matches[-1].end() :].strip()
        message = re.sub(r"^(?:ki|ke)\s+", "", message, flags=re.IGNORECASE)
        message = message.strip(" \t\r\n.,!?\"'“”‘’")
        return message[:1000] or None
