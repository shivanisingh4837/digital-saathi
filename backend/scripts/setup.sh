#!/usr/bin/env bash
# One-time local setup for the backend, including the sentence-transformer model.
#   cd backend && ./scripts/setup.sh            # full setup (model included)
#   ./scripts/setup.sh --keywords               # skip the model (rules only, fast)
set -euo pipefail
cd "$(dirname "$0")/.."

# ---- pick Python 3.10+ (3.11 matches the Docker image) ----
version_ok() {  # $1 = python executable
  "$1" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null
}
PY=""
for candidate in ${PYTHON:-} python3.12 python3.11 python3.10 python3; do
  if command -v "$candidate" >/dev/null 2>&1 && version_ok "$candidate"; then
    PY="$candidate"; break
  fi
done
if [ -z "$PY" ]; then
  echo "ERROR: Python 3.10 or newer is required (found: $(python3 --version 2>&1))."
  echo "Install Python 3.11, then run this script again:"
  echo "  macOS (Homebrew):  brew install python@3.11"
  echo "  or download it from https://www.python.org/downloads/"
  exit 1
fi
echo "==> Python: $($PY --version) ($(command -v "$PY"))"

# Rebuild .venv if it was made with an older Python.
if [ -d .venv ] && ! version_ok .venv/bin/python; then
  echo "==> Existing .venv uses $(.venv/bin/python --version 2>&1); recreating it with $($PY --version)"
  rm -rf .venv
fi
if [ ! -d .venv ]; then
  echo "==> Creating virtual environment (.venv)"
  "$PY" -m venv .venv
fi
# shellcheck disable=SC1091
source .venv/bin/activate
python -m pip install --upgrade pip >/dev/null

echo "==> Installing API packages"
pip install -r requirements-dev.txt

if [ "${1:-}" = "--keywords" ]; then
  echo "==> Skipping the model (INTENT_BACKEND=keywords)"
  echo "Start with: INTENT_BACKEND=keywords uvicorn app.main:app --reload"
  exit 0
fi

echo "==> Installing PyTorch (CPU only)"
if [ "$(uname -s)" = "Darwin" ]; then
  pip install torch                       # macOS wheels are CPU/Apple-silicon already
else
  pip install torch --index-url https://download.pytorch.org/whl/cpu
fi

echo "==> Installing sentence-transformers"
pip install -r requirements-ml.txt

echo "==> Downloading the intent model"
python -m scripts.download_model

echo "==> Running tests (including the real-model tests)"
pytest -q

echo
echo "Setup complete. Start the API with:"
echo "  source .venv/bin/activate && uvicorn app.main:app --reload"
echo "Then check http://localhost:8000/api/health  ->  \"intent_mode\": \"embeddings\""
