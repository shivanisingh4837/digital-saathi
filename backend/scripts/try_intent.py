"""Try the REAL sentence-transformer intent model on test sentences.

Run from backend/ after installing the model packages:
    pip install torch --index-url https://download.pytorch.org/whl/cpu
    pip install -r requirements-ml.txt
    python -m scripts.try_intent                 # built-in sentences
    python -m scripts.try_intent sentences.txt   # one sentence per line, optional "|contact"
    python -m scripts.try_intent --explain       # also show the 5 closest example sentences

Prints the intent, the embedding score and where the answer came from, so you can
see what the model gets right and pick a good INTENT_THRESHOLD."""
from __future__ import annotations

import logging
import os
import sys

os.environ.setdefault("INTENT_BACKEND", "embeddings")
os.environ.setdefault("LOG_LEVEL", "WARNING")

from app.core.dependencies import get_understand_service  # noqa: E402

logging.basicConfig(level=logging.ERROR)   # keep the output to the results table

DEFAULT = [
    ("Priya ko bolo ki main kal subah aaunga", "Priya"),
    ("Priya ko bolo ki main kal subah aaunga", None),
    ("Sharma ji ko phone lagao", "Sharma ji"),
    ("beti se video pe baat karao", "beti"),
    ("Bhajan ko phone lagao", "Bhajan"),
    ("main ghar pahunch gaya Rahul ko bata do", "Rahul"),
    ("Kishore Kumar ke purane gaane sunao", None),
    ("aaj baarish hogi kya", None),
    ("mandir kaise jaun", None),
    ("ye message asli hai kya", None),
    ("प्रिया को बोलो कि मैं कल आऊंगा", "प्रिया"),
    ("राहुल को फोन लगाओ", "राहुल"),
    ("dawai ka time ho gaya", None),
    ("mujhe ek 56789027 ka contact add krna h", "Priya"),
]


def load(path: str) -> list[tuple[str, str | None]]:
    rows = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            text, _, contact = line.partition("|")
            rows.append((text.strip(), contact.strip() or None))
    return rows


def main() -> None:
    service = get_understand_service()
    print(f"intent mode: {service.intent_mode}  (threshold {service.threshold})")
    if service.intent_mode != "embeddings":
        print("Model not loaded - install requirements-ml.txt (see the top of this file).")
    args = [a for a in sys.argv[1:] if a != "--explain"]
    explain = "--explain" in sys.argv[1:]
    rows = load(args[0]) if args else DEFAULT
    print(f"{'intent':<12} {'score':>6}  {'source':<9}  sentence  [contact]")
    for text, contact in rows:
        r = service.recognize_intent(text, contact)
        tag = f"  [{contact}]" if contact else ""
        print(f"{r.intent.value:<12} {r.confidence:>6.3f}  {r.source.value:<9}  {text}{tag}")
        if explain:
            for label, sentence, score in service.nearest_examples(text, contact):
                print(f"{'':<14}{score:>6.3f}  {label:<11}  {sentence}")


if __name__ == "__main__":
    main()
