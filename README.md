# Digital Saathi

A voice-first phone helper for older Indians. The elder speaks in Hindi or Hinglish; Saathi
understands the request, confirms it aloud, opens the right app with everything filled in, and
teaches the last tap. It checks messages for scam signs, refuses money and OTP requests, and
alerts the family member who handles money.

Built for the Scaler x Wispr Flow "India Runs on Voice" hackathon (theme: Everyday access for all).
**Runs with zero API keys.**

## Run it

### With Docker (what judges run)

```bash
git clone <repo-url>
cd digital-saathi
docker compose up --build
```

The first build downloads PyTorch (CPU) and the sentence-transformer intent model and bakes the
model into the image (a few minutes). After that the container runs fully offline.

- App: <http://localhost:8000> - API docs: <http://localhost:8000/docs>
- Health: <http://localhost:8000/api/health> shows `"intent_mode": "embeddings"` when the model is loaded.
- Faster build without the model (keyword rules only): `INTENT_BACKEND=keywords docker compose up --build`

No `.env` file and no API keys are needed. `.env.example` lists every setting with a safe default.

### Locally (development)

Needs **Python 3.10+** (3.11 recommended, same as Docker). macOS: `brew install python@3.11`.

```bash
cd backend
./scripts/setup.sh              # venv + packages + PyTorch CPU + model download + tests
source .venv/bin/activate
uvicorn app.main:app --reload   # http://localhost:8000/docs
```

`./scripts/setup.sh --keywords` skips the model. `python -m scripts.try_intent` prints the intent and score
for test sentences with the real model. A Postman collection is in `docs/postman_collection.json`.

## Flutter app (Round 2 UI)

Voice-first app in `app/` (Hindi / Hinglish, hands-free). Against the hosted API:

```bash
cd app
flutter pub get
flutter run -d chrome --dart-define=API_KEY=$(cat ../.secrets/api_keys)
```

- `--dart-define=API_BASE_URL=...` points it at another backend (default: the Cloud Run URL).
- `--dart-define=FAKE_API=true` runs with no backend; `SIMULATE_VOICE=true` types sample
  phrases instead of using the mic; `HANDS_FREE=false` turns off automatic listening.
- On the web, confirming a message or call opens in-app demo Messages / Dialer screens with an
  accessibility guide (a ring over the button to press). Nothing is really sent.
- Tests: `flutter test --exclude-tags live` (offline), `flutter test --tags live` (hosted API).

## Repository layout

```
app/        Flutter app (Android APK + web build)
backend/    Python FastAPI service (rules; LLM hooks for later)
docs/       API contract
scripts/    build_web.sh copies the Flutter build into backend/app/static
```

## Backend structure

```
backend/app/
  main.py          FastAPI app, error handlers, serves the web build
  api/             Endpoint definitions: one router per API + router.py (all under /api)
  services/        Business logic: one class per API
  schemas/         Request/response DTOs that validate API input and output (+ enums)
  utils/           Reusable helpers: text processing, keyword matching, spoken numbers,
                   YAML loading, replies, embedding model
  core/            config.py (settings), security.py (headers, size + rate limits),
                   dependencies.py (cached providers used via Depends)
  domain/          Placeholder: request classifier, extractors, checkers (to be rebuilt)
  data/            Editable YAML: keywords, intent examples, lessons, countries, replies
  llm/             Placeholder for later LLM features
backend/tests/     Automated tests
```

## API

| Endpoint | Purpose |
|---|---|
| `POST /api/understand` | One call per spoken command: intent, contact name, message, query |
| `POST /api/scam-check` | Scam red flags (`mode=check`) or content check + speakable text (`mode=read_aloud`) |
| `POST /api/contact/parse` | Spoken name + number to a validated international number |
| `POST /api/ask` | Step-by-step lesson for "kaise karte hain?" |
| `GET /api/health` | Status, intent mode, LLM state |

See `docs/api.md` for request and response examples.

## Tests

```bash
cd backend && source .venv/bin/activate
pytest              # everything; real-model tests skip when the model is not installed
pytest -m model -v  # only the tests that use the real sentence-transformer
```

## Privacy

The backend receives only text. Contacts, phone numbers and the elder's name stay on the phone.
Nothing is stored on the server.

## Deploy for judging (Google Cloud Run)

The APK runs on the judges' phones, so the backend must be online at a public HTTPS URL.

```bash
gcloud auth login && gcloud config set project <PROJECT_ID>   # one time
scripts/deploy_cloudrun.sh                                   # prints the live URL
python backend/scripts/smoke_test.py https://<live-url>      # must say ALL PASSED
scripts/build_web.sh --apk https://<live-url>                # web + APK that talk to it
scripts/deploy_cloudrun.sh                                   # redeploy so /saathi.apk is served
python backend/scripts/smoke_test.py https://<live-url>
```

- One instance stays warm (`MIN_INSTANCES=1`): the model is loaded before the judges' first tap.
- After judging: `MIN_INSTANCES=0 scripts/deploy_cloudrun.sh` (scales to zero, no idle cost).
- The rate limit (60/min per user) sees each user's real IP (`FORWARDED_ALLOW_IPS=*`, Cloud Run only).

## Deploy for free (Render, no card)

Keyword-rules mode (`backend/Dockerfile.render`, ~55 MB RAM) on Render's free plan.

1. Push the repo to GitHub.
2. <https://render.com> -> sign up with GitHub -> **New** -> **Blueprint** -> pick this repo.
   Render reads `render.yaml` and builds `backend/Dockerfile.render` (~3 min).
3. Check: `python backend/scripts/smoke_test.py https://<name>.onrender.com --keywords`
4. Keep it awake (free services sleep after 15 idle minutes): on <https://cron-job.org> (free) add a
   job that opens `https://<name>.onrender.com/api/health` every 10 minutes.
5. APK: `scripts/build_web.sh --apk https://<name>.onrender.com`, commit `backend/app/static/`, push
   (Render redeploys and serves `/saathi.apk`).
