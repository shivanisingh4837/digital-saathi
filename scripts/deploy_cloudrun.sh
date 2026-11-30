#!/usr/bin/env bash
# Deploy the backend (API + web app + APK download) to Google Cloud Run.
#
# One-time setup:
#   1. Install the gcloud CLI and run:  gcloud auth login
#   2. Pick or create a project:       gcloud config set project <PROJECT_ID>
#      (a billing account must be linked; normal judging traffic stays in the free tier)
#   3. Turn on the services:           gcloud services enable run.googleapis.com \
#                                        cloudbuild.googleapis.com artifactregistry.googleapis.com
#   4. Let the build robot read the upload (new projects fail with "storage.objects.get" otherwise):
#        N=$(gcloud projects describe <PROJECT_ID> --format='value(projectNumber)')
#        gcloud projects add-iam-policy-binding <PROJECT_ID> \
#          --member=serviceAccount:$N-compute@developer.gserviceaccount.com --role=roles/run.builder
#
# Usage (from the repo root):
#   scripts/deploy_cloudrun.sh                 # deploy
#   MIN_INSTANCES=0 scripts/deploy_cloudrun.sh # after judging: allow scale to zero (no idle cost)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERVICE="${SERVICE:-digital-saathi}"
REGION="${REGION:-asia-south1}"          # Mumbai: closest to judges in India
# 1 = always one warm copy: no cold start, the model is already loaded for the judges.
MIN_INSTANCES="${MIN_INSTANCES:-1}"

# API keys: the app must send one in X-API-Key. Kept only in .secrets/api_keys (git-ignored)
# and on Cloud Run. Created on the first deploy. To rotate: put "new,old" in the file, deploy,
# ship the new APK, then leave only "new" and deploy again.
KEY_FILE="$ROOT/.secrets/api_keys"
if [[ -z "${SAATHI_API_KEYS:-}" ]]; then
  if [[ ! -s "$KEY_FILE" ]]; then
    mkdir -p "$(dirname "$KEY_FILE")"
    python3 -c "import secrets; print(secrets.token_urlsafe(32))" > "$KEY_FILE"
    chmod 600 "$KEY_FILE"
    echo "Created a new API key in .secrets/api_keys (never commit this file)."
  fi
  SAATHI_API_KEYS="$(tr -d '[:space:]' < "$KEY_FILE")"
fi

# Optional keys for /api/ask (same folder, one key per file, never committed):
#   .secrets/gemini_api_key   Google AI Studio key  -> AI steps for phone settings
#   .secrets/youtube_api_key  YouTube Data API key  -> live search on official channels
# Missing file = that feature falls back (settings screen only / channel search link).
read_key() { [[ -s "$ROOT/.secrets/$1" ]] && tr -d '[:space:]' < "$ROOT/.secrets/$1" || true; }
GEMINI_API_KEY="${GEMINI_API_KEY:-$(read_key gemini_api_key)}"
YOUTUBE_API_KEY="${YOUTUBE_API_KEY:-$(read_key youtube_api_key)}"
GEMINI_MODEL="${GEMINI_MODEL:-gemini-flash-latest}"
echo "AI steps (Gemini): $([[ -n "$GEMINI_API_KEY" ]] && echo on || echo OFF)   Video search (YouTube): $([[ -n "$YOUTUBE_API_KEY" ]] && echo on || echo OFF)"

# The first build installs torch and downloads the model: allow 30 min (default is 10).
gcloud config set builds/timeout 1800 >/dev/null

echo "Deploying $SERVICE to $REGION (min instances: $MIN_INSTANCES) ..."
gcloud run deploy "$SERVICE" \
  --source "$ROOT/backend" \
  --region "$REGION" \
  --allow-unauthenticated \
  --port 8000 \
  --memory 2Gi \
  --cpu 1 \
  --min-instances "$MIN_INSTANCES" \
  --max-instances 3 \
  --concurrency 20 \
  --timeout 60 \
  --cpu-boost \
  --set-env-vars "^|^FORWARDED_ALLOW_IPS=*|LOG_LEVEL=INFO|API_KEYS=$SAATHI_API_KEYS|GEMINI_API_KEY=$GEMINI_API_KEY|GEMINI_MODEL=$GEMINI_MODEL|YOUTUBE_API_KEY=$YOUTUBE_API_KEY"

# The regional URL (https://<service>-<project-number>.<region>.run.app) never changes; use it
# in the APK and the submission. status.url is the older random-looking alias of the same service.
NUMBER="$(gcloud projects describe "$(gcloud config get-value project 2>/dev/null)" --format 'value(projectNumber)')"
URL="https://$SERVICE-$NUMBER.$REGION.run.app"
echo
echo "Live at: $URL"
echo "Check it: python3 backend/scripts/smoke_test.py $URL"
echo "Rebuild the APK if the key changed: scripts/build_web.sh --apk $URL"
