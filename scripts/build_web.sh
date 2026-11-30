#!/usr/bin/env bash
# Builds the Flutter web app (and optionally the APK) and copies them into the
# backend so `docker compose up` serves them. Run from the repo root.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STATIC="$ROOT/backend/app/static"

# The app sends this key in X-API-Key (first key in .secrets/api_keys, made by deploy_cloudrun.sh).
KEY_FILE="$ROOT/.secrets/api_keys"
API_KEY="${SAATHI_API_KEY:-}"
if [[ -z "$API_KEY" && -s "$KEY_FILE" ]]; then
  API_KEY="$(tr -d '[:space:]' < "$KEY_FILE" | cut -d, -f1)"
fi
[[ -z "$API_KEY" ]] && echo "WARNING: no API key found; the app will get 401 from a deployed server." >&2

cd "$ROOT/app"
flutter build web --release --dart-define=API_BASE_URL=/api --dart-define=API_KEY="$API_KEY"
rm -rf "$STATIC/web"
mkdir -p "$STATIC"
cp -r build/web "$STATIC/web"
echo "Web build copied to backend/app/static/web"

# APK: the phone is not on the server, so it needs the full public URL.
#   scripts/build_web.sh --apk https://saathi-xxxx.a.run.app
if [[ "${1:-}" == "--apk" ]]; then
  URL="${2:-}"
  if [[ -z "$URL" || "$URL" != https://* ]]; then
    echo "Usage: scripts/build_web.sh --apk https://<your-backend-url>   (https, no trailing /api)" >&2
    exit 1
  fi
  flutter build apk --release --dart-define=API_BASE_URL="${URL%/}/api" --dart-define=API_KEY="$API_KEY"
  cp build/app/outputs/flutter-apk/app-release.apk "$STATIC/saathi.apk"
  echo "APK (talks to ${URL%/}/api) copied to backend/app/static/saathi.apk"
fi
