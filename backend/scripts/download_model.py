"""Download the sentence-transformer intent model into the local cache and check it works.

Used by scripts/setup.sh (local) and by the Dockerfile (baked into the image), so the
running app never needs to download anything.

    python -m scripts.download_model            # model from INTENT_MODEL or the default
    python -m scripts.download_model <model-id>
Exit code 0 = model ready, 1 = failed."""
from __future__ import annotations

import os
import sys
import time

DEFAULT_MODEL = "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"


def main() -> int:
    model_id = sys.argv[1] if len(sys.argv) > 1 else os.getenv("INTENT_MODEL", DEFAULT_MODEL)
    print(f"Downloading intent model: {model_id}")
    started = time.time()
    try:
        from sentence_transformers import SentenceTransformer
    except ImportError:
        print("sentence-transformers is not installed. Run: pip install -r requirements-ml.txt")
        return 1
    try:
        model = SentenceTransformer(model_id, device="cpu")
        vectors = model.encode(["Priya ko bolo ki main kal aaunga", "प्रिया को फोन लगाओ"],
                               normalize_embeddings=True)
    except Exception as exc:  # network, disk, corrupt download...
        print(f"Model download/check failed: {type(exc).__name__}: {exc}")
        return 1
    print(f"Model ready: {vectors.shape[1]}-dim vectors, {time.time() - started:.1f}s")
    print(f"Cached in: {os.getenv('HF_HOME', '~/.cache/huggingface')}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
