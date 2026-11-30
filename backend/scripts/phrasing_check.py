"""How well does intent detection handle natural phrasings it was NOT written for?

    python -m scripts.phrasing_check              # with the model (embeddings), if installed
    INTENT_BACKEND=keywords python -m scripts.phrasing_check   # keyword rules only

Prints the score and every miss. These sentences are deliberately NOT in intent_examples.yaml
or the keyword lists: they measure generalisation. Don't add them there to "fix" the score."""
from __future__ import annotations

import logging
import os

os.environ.setdefault("INTENT_BACKEND", "embeddings")
os.environ.setdefault("LOG_LEVEL", "ERROR")
logging.basicConfig(level=logging.ERROR)

from app.core.dependencies import get_understand_service  # noqa: E402
from app.schemas.understand import UnderstandRequestDTO  # noqa: E402

CASES = [
    ("beti se baat karni hai", "beti", "call"), ("Rahul ko ghanti maaro", "Rahul", "call"),
    ("Priya ko dial karo", "Priya", "call"),
    ("beta ko dikhna hai video pe", "beta", "video_call"), ("Priya ka chehra dekhna hai", "Priya", "video_call"),
    ("Priya tak ye pahuncha do ki main thik hoon", "Priya", "message"),
    ("Rahul ko khabar kar do ki main aa gaya", "Rahul", "message"),
    ("Priya ko likh ke bhej do kal aaungi", "Priya", "message"),
    ("Rahul ko meri tasveer bhej do", "Rahul", "send_photo"),
    ("beti ko meri awaaz mein bolke bhejo", "beti", "send_voice"),
    ("kuch purane geet sunao", None, "youtube"), ("Mohammed Rafi sunna hai", None, "youtube"),
    ("Ramayan dikhao", None, "youtube"), ("koi accha bhajan bajao", None, "youtube"),
    ("kal kitni garmi padegi", None, "search"), ("diabetes mein kya khaye", None, "search"),
    ("aaj cricket match kaun jeeta", None, "search"), ("sone ka rate kya chal raha hai", None, "search"),
    ("paas mein koi hospital hai kya", None, "maps"), ("station jaana hai", None, "maps"),
    ("mandir tak kaise pahunchu", None, "maps"),
    ("ye kya likha hai padh ke batao", None, "read_aloud"), ("is message mein kya aaya hai", None, "read_aloud"),
    ("ye link khol du kya", None, "scam_check"), ("kya ye call fraud tha", None, "scam_check"),
    ("Sharma ji ka number rakh lo", None, "add_contact"), ("doctor ka number save karna hai", None, "add_contact"),
    ("photo kaise bhejte hain", None, "how_to"), ("mujhe sikhao video call karna", None, "how_to"),
    ("haan theek hai", None, "unknown"),
]


def main() -> None:
    service = get_understand_service()
    print(f"intent mode: {service.intent_mode}")
    misses = []
    for text, contact, expected in CASES:
        r = service.handle(UnderstandRequestDTO(text=text, language="hinglish", contact=contact))
        if r.intent != expected:
            misses.append((text, expected, r.intent, r.confidence, r.source))
    print(f"{len(CASES) - len(misses)}/{len(CASES)} correct\n")
    for text, expected, got, conf, src in misses:
        print(f"  MISS {text!r}: expected {expected}, got {got} ({conf}, {src})")


if __name__ == "__main__":
    main()
