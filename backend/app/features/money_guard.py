from pathlib import Path

import yaml


class MoneyGuard:
    SAY_HI = "Paise ke kaam mein main madad nahi karta. Yeh kaam family ke saath kijiye."

    def __init__(self, keywords_path: Path | None = None) -> None:
        path = keywords_path or Path(__file__).parents[1] / "data" / "keywords" / "money.yaml"
        self.rules = yaml.safe_load(path.read_text(encoding="utf-8"))

    @staticmethod
    def _contains(text: str, phrase: str) -> bool:
        return f" {phrase} " in f" {text} "

    def check(self, text: str) -> dict[str, str] | None:
        otp_terms = [w for w in self.rules["otp_words"] if self._contains(text, w)]
        share_terms = [w for w in self.rules["share_words"] if self._contains(text, w)]
        money_terms = [w for w in self.rules["money_words"] if self._contains(text, w)]
        money_actions = [w for w in self.rules["money_actions"] if self._contains(text, w)]

        if otp_terms and share_terms:
            return {
                "money_kind": "otp",
                "matched": ", ".join(dict.fromkeys(otp_terms + share_terms)),
                "say_hi": self.SAY_HI,
            }

        # A request to reveal a balance is a sensitive money action as well.
        asks_balance = "balance" in money_terms and bool(share_terms)
        if money_terms and (money_actions or asks_balance):
            return {
                "money_kind": "money",
                "matched": ", ".join(dict.fromkeys(money_terms + money_actions + share_terms)),
                "say_hi": self.SAY_HI,
            }
        return None
