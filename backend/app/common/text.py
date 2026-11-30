import re

from indic_transliteration import sanscript


class TextNormalizer:
    """Normalize Hindi/Hinglish commands into comparable Roman text."""

    _variant_map = {
        "msg": "message",
        "massage": "message",
        "gana": "gaana",
        "gane": "gaane",
    }

    def normalize(self, text: str) -> str:
        text = sanscript.transliterate(
            text, sanscript.DEVANAGARI, sanscript.ITRANS
        )
        text = text.lower().replace("₹", " rupees ")
        text = re.sub(r"[^a-z0-9\s]", " ", text)
        words = [self._variant_map.get(word, word) for word in text.split()]
        return " ".join(words)
