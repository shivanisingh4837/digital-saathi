from pathlib import Path

import yaml


class IntentClassifier:
    def __init__(self, keywords_path: Path | None = None) -> None:
        path = keywords_path or Path(__file__).parents[1] / "data" / "keywords" / "commands.yaml"
        self.rules = yaml.safe_load(path.read_text(encoding="utf-8"))

    @staticmethod
    def contains(text: str, phrase: str) -> bool:
        return f" {phrase} " in f" {text} "

    def classify(self, text: str) -> str:
        if any(self.contains(text, word) for word in self.rules["learn_words"]):
            return "how_to"
        if any(self.contains(text, word) for word in self.rules["call_words"]):
            return "call"
        if any(self.contains(text, word) for word in self.rules["message_words"]):
            return "send_message"
        return "unknown"
