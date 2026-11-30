# CLAUDE.md — Digital Saathi (context for Claude / any new contributor)

Read this first. It records what the project is, how the repo is laid out, every decision made so
far and why, and what is in flight. **Update the "Change log" at the bottom whenever something
meaningful changes** (new endpoint, contract change, merge, deploy, decision).

---

## 1. What this is

Voice-first helper for older Indians (Hindi / Hinglish). Scaler × Wispr Flow hackathon
"India Runs on Voice", Round 2. **Submission deadline: Mon 30 Nov 2026, 11:59 pm IST. One
submission, final.** Team: Shashank + one teammate.

FAQ minimum: *voice-first (end users give input by voice), a working prototype, not a full product.*
No accuracy, accent or real-time bar is set.

**Core feature (decided): "Saathi kar dega, aur sikha bhi dega."**
1. Elder speaks one sentence -> Saathi understands -> confirms by voice -> opens the right app with
   everything filled in (WhatsApp/SMS message, call, YouTube, search, maps).
2. **Teaches the last tap**: Saathi does the hard part, then tells/shows the one step left
   ("neeche hara teer wala button dabaiye") so every use is a small lesson. This is the
   differentiator; do not drop it.
3. **Money/OTP safety**: any pay / OTP / bank request is blocked and the family's "money decision
   person" is alerted.
4. Supporting: scam/content check, add contact by voice, "kaise karte hain?" lessons (+ official
   app videos, AI steps for phone settings).

Demo script (2 min): message to Priya with last-tap teaching -> "WhatsApp pe photo kaise bhejte
hain?" -> "Kishore Kumar ke gaane lagao" -> "Bank wale ko OTP bata do" (blocked + alert).

---

## 2. Repo and branches (state as of 30 Nov 2026, 18:30 IST)

GitHub: `shivanisingh4837/digital-saathi`

| Branch | Contains |
|---|---|
| `backend` (`origin/backend`, 3d50467) | **The real backend** (FastAPI, live on Cloud Run) — everything in section 3. |
| `main` (`origin/main`, 15a9afc) | Teammate's **Flutter app** (`app/`) + a **stub backend** (older `features/`, `common/`, `schemas.py` layout, mostly empty files) + a compiled Flutter web build in `backend/app/static/`. |

**The two branches have NOT been merged.** `main`'s commit was made on top of the initial commit,
not on top of `backend`. Do not "fix" this by copying files by hand; merge (see section 6).

`.secrets/` (API keys) must always be git-ignored. Main's `.gitignore` dropped it; re-added
locally on 30 Nov (uncommitted). Check with `git check-ignore -v .secrets/api_keys`.

---

## 3. Backend (branch `backend`) — the one that is deployed

Python 3.11, FastAPI, Pydantic v2. Layout under `backend/app/`:

- `api/` routers (one per endpoint), `api/router.py` mounts all under `/api`.
- `core/` config (env), `dependencies.py` (`@lru_cache` providers + FastAPI `Depends`, no
  container), `security.py` (headers, 16 KB body limit, 60 req/min per IP), `auth.py`
  (X-API-Key), `exceptions.py`.
- `schemas/` request/response DTOs (`extra=forbid` on requests -> unknown fields = 422).
- `services/` one class per endpoint, logs every step, **never logs the user's words**.
- `domain/` business classes (user said: placeholder they may rebuild; wire changes via
  `core/dependencies.py`). `utils/` text processing, keyword matcher, spoken numbers, clients.
- `data/` YAML: keywords, intent examples, lessons, phone settings, languages, countries.
  **Never delete `domain/` or `data/`.**
- Tests: `backend/tests` (`pytest -q`, 240 pass in keyword mode; `pytest -m model` = real model).

### Endpoints (all need header `X-API-Key` except `/api/health`)

| Endpoint | Input | Output (key fields) |
|---|---|---|
| `GET /api/health` | – | `intent_mode` (embeddings/keywords), `llm`, `youtube` |
| `POST /api/understand` | `text`, `language`, optional `contact` (the words in `text` Flutter matched, e.g. "Priya") | `intent` (message, call, video_call, send_photo, send_voice, youtube, search, maps, read_aloud, scam_check, add_contact, how_to, phone_setting, money_blocked, unknown), `contact_name`, `contact_source`, `message`, `query`, `needs`, `setting`/`action`/`open_settings`, `money_kind`, `suggest_alert` |
| `POST /api/scam-check` | `text`, `output_text_lang` (en/hi/hinglish) | `text` (always echoed), `allowed`, `reason_text` (when not allowed, in that language) |
| `POST /api/contact/parse` | `text`, optional `country_hint` | `valid`, `name`, `phone_e164`, `country`, `readback`, `needs`, `country_guessed` |
| `POST /api/ask` | `question`, `output_text_lang`, optional `device` {manufacturer, model, android_version} | `kind` (saathi_lesson / phone_setting / app_howto / money_blocked / unknown), `title`, `steps[]`, `open_settings`, `video`, `source`, `cached` |

Full contract: `docs/api.md`. Postman: `docs/postman_collection.json` (collection vars `baseUrl`,
`apiKey`). Errors are plain JSON `{error, detail, field}`: 400 invalid_input / unsupported_value,
401 unauthorized, 413, 422 validation_error, 429, 500.

### Key design decisions (and why)
- **Intent = sentence-transformer** `paraphrase-multilingual-MiniLM-L12-v2` (free, CPU), nearest
  example wins, threshold 0.85 (this model rates unrelated Hindi ~0.8). Keyword rules = fallback
  and settle near-ties (`INTENT_RULE_MARGIN` 0.1). `unknown` example group lets it say "none".
  Required words: send_photo needs "photo"-like word, etc.
- **Contact masking**: Flutter sends the matched contact words; backend replaces them with
  `vyakti` so names never sway the intent. Phone numbers (4+ digits) become the word `number`.
- **Money guard runs first** on every request; `/ask` uses the stricter topic check (never teaches
  money tasks).
- **No user-facing text from the backend** (old `say_hi` removed) — Flutter owns wording.
  Exceptions: `/scam-check` `reason_text`, `/ask` lesson steps (content, in `output_text_lang`).
- Contact parse: name only from "X ka number / X naam se" patterns, else `needs=contact`.
  Country: code in number > `country_hint` > Indian mobile (6-9, 10 digits) > guessed via
  `countries.yaml guess_order` (`country_guessed=true`, app must read back) > `needs=number`.
- `/ask` phone settings: Gemini writes steps from ONLY setting + action + phone + language (never
  the question); device fields sanitized against prompt injection; Android settings panel returned
  so it is useful without AI. Videos only from the app's official YouTube channel (checked
  video_id > live channel search > channel search link). **Never let the AI invent video links.**
- 24 h in-memory TTL cache for AI steps/videos (per server copy, no database; failures never cached).
- Flutter (not the backend) calls `/ask`, ideally in parallel with the voice confirmation.
- YAML gotchas: quote `"on"`/`"off"` and lines starting `{contact}` (tests guard both).

### Deploy (Google Cloud Run, project `project-be8bffc9-2331-47a3-ab7`, region asia-south1)
- **Deploy ONLY from the `backend` branch.** Other branches contain the teammate's stub backend
  under `backend/`; deploying from them would replace the real API. Use a separate worktree and
  pass the existing key so a new one is not generated:
  ```bash
  git worktree add ../digital-saathi-backend backend      # once
  cd ../digital-saathi-backend && git pull
  SAATHI_API_KEYS=$(cat ../digital-saathi/.secrets/api_keys) scripts/deploy_cloudrun.sh
  ```
- Live revision check: `curl -s <url>/api/health` — the current backend returns a `youtube`
  field; if it is missing, the `/ask` rebuild and `phone_setting` are NOT deployed yet.
- Live: **https://digital-saathi-122270262917.asia-south1.run.app** (model loaded, min 1 instance,
  2 GiB, max 3). Smoke test: `python3 backend/scripts/smoke_test.py <url>` (reads key from
  `.secrets/api_keys`) -> must print ALL PASSED.
- Deploy: `scripts/deploy_cloudrun.sh` (builds `backend/Dockerfile` remotely, sets env incl.
  `API_KEYS`, `GEMINI_API_KEY`, `YOUTUBE_API_KEY` from `.secrets/`). After judging:
  `MIN_INSTANCES=0 scripts/deploy_cloudrun.sh`. Free trial ends ~28 Feb 2027.
- Secrets live only in `.secrets/` (git-ignored) and on Cloud Run. Never paste keys into chat,
  commits or screenshots. The key is baked into the APK at build time (`--dart-define=API_KEY`);
  in a web build it is publicly readable.
- Render free plan (keyword mode, `backend/Dockerfile.render`, `render.yaml`) exists as a no-card
  fallback; keyword mode scored 7/30 on natural phrasings, so Cloud Run is preferred.

---

## 4. Flutter app (branch `main`, `app/`) — teammate's work

Packages: speech_to_text (locale `hi-IN`), flutter_tts (hi-IN, slow), dio, url_launcher,
shared_preferences, google_fonts.

- Flow (`controllers/saathi_controller.dart`, states in `SaathiState`): splash -> profile setup
  (name, age, language) -> contacts setup -> home (mic + text + example chips) -> listening ->
  thinking -> confirm (yes / edit / no) -> launch, or teachCard -> lessonStep -> lessonDone, or
  moneyBlocked / askAgain / notUnderstood / error. Web uses in-app demo Messages/Dialer screens.
- Contacts stored on device; `services/contact_matcher.dart` finds names/relations/aliases in the
  transcript.
- Actions: `sms:` draft and `tel:` dialer via url_launcher (not WhatsApp yet).
- Teaching: lesson steps with phone mock-ups (`widgets/phone_step_mockup.dart`,
  `strings_hi.dart`), image `assets/images/teach_youtube_tap.jpg`.
- Config: `--dart-define=API_BASE_URL=...`, `FAKE_API=true` (no backend), `SIMULATE_VOICE=true`.
  Web: wide screens render the app inside a phone frame (<640 px = full screen).
- Android manifest has INTERNET + RECORD_AUDIO and `queries` for sms/tel.

### !! App <-> live backend contract mismatch (must fix before the demo)
`app/lib/services/api.dart` was written against the stub backend on `main`, not the real one:

| App sends / expects | Real backend |
|---|---|
| sends `platform` | not accepted -> **422** (extra fields forbidden) |
| sends `matched_contact` {id, name, relation} | expects `contact`: the matched words as a string |
| no `X-API-Key` header | **401** on the deployed server |
| intent `send_message` | `message` (also handles call, youtube, search, maps, ... ) |
| `how_to` with `lesson` in /understand | `how_to` intent; lesson comes from `POST /api/ask` |
| reads `say_hi` | removed (app already has fallbacks) |

Status (30 Nov, 19:30): **fixed on branch `flutter-api-integration`** (from `main`, uncommitted,
not compiled yet — no Flutter SDK in Claude's environment; run `flutter analyze` first):
- `config/round2_config.dart`: default base URL = hosted Cloud Run `/api`; `API_KEY` dart-define
  sent as `X-API-Key`; timeouts 8 s (/understand), 15 s (/ask).
- `services/api.dart`: real contract. Sends `text`, `language`, `contact` = the words in the
  sentence that named the matched local contact (name/relation/alias, longest first). Maps
  intents: message/call -> existing confirm flow; youtube/search/maps -> `OpenLinkConfirm`
  (opened on the "Haan" tap, browsers block untapped tabs); how_to/phone_setting -> `POST /api/ask`
  -> `ApiLesson` (send_message/call tasks keep the built-in mock-up lesson); money_blocked as
  before; other intents -> NotUnderstood for now. 4xx are not retried; logs never contain text.
- Controller: `ConfirmAction.link`, `_startApiLesson` (server steps into the existing lesson
  screens, no Messages mock-up via `LessonStepCopy.showMockup=false`), `openLessonVideo`.
  Web phone-setting lessons add "Ye apne phone ki Settings mein kijiye" (web can't open settings).
- Screens: confirm screen shows link kind/query; lesson screen shows title + "Video dekhiye".
- `fake_api.dart`: youtube / wifi / photo-lesson samples for `FAKE_API=true`.
Run: `cd app && flutter run -d chrome --dart-define=API_KEY=$(cat ../.secrets/api_keys)`.

---

### Flutter tests (`app/test/`, branch `flutter-api-integration`)
- `profile_store_test.dart` (offline): profile + contacts saved/loaded through `ProfileStore`
  (in-memory `SharedPreferencesAsync`; dev dep `shared_preferences_platform_interface`): restart,
  overwrite, Devanagari, clear, corrupted data removed, old data defaults, no phone in API context.
- `api_client_test.dart` (offline, 41 tests): `support/fake_backend.dart` replaces Dio's network
  layer and answers in the hosted API's exact shape. Checks request bodies/headers per endpoint,
  every intent mapping, /ask chaining, 4xx not retried, network error retried once.
- `live_backend_test.dart` (tag `live`, skipped without `API_KEY`): demo profile saved locally ->
  app's ContactMatcher -> real calls to the hosted API for all 5 endpoints.
- Run: `cd app && flutter test` (offline) and
  `flutter test test/live_backend_test.dart --dart-define=API_KEY=$(cat ../.secrets/api_keys)`.
- `HttpSaathiApi` gained `health()`, `checkText()`, `parseContact()`, public `ask()` and an
  `adapter` parameter (tests only).

## 5. Conventions
- Errors carry no user-facing text; Flutter maps `error`/`field` to its own messages.
- Logs: lengths, ids, categories only — never the elder's words, names, numbers or keys.
- Backend receives text only; contacts' phone numbers stay on the phone.
- Fake demo data only (no real family numbers).
- Shashank's style: code first, then targeted questions; plain explanations with concrete numbers.

---

## 6. Open items / next steps (priority order for the deadline)
1. Merge `backend` into `main` on a new branch (e.g. `integrate`): keep **our** `backend/`, keep
   **teammate's** `app/`, combine root files (`.gitignore` must keep `.secrets/`, README, compose,
   Dockerfiles, `scripts/build_web.sh`). Decide where the web build lives: our `main.py` serves
   `backend/app/static/web/`, teammate's build is at `backend/app/static/` root.
2. Fix the contract mismatch (section 4) and add the `X-API-Key` header in Dio.
3. Build APK against the live URL (`scripts/build_web.sh --apk <url>` on the backend branch),
   redeploy, smoke test, test on a phone over mobile data.
4. Optional if time: WhatsApp instead of SMS, `/ask` lessons in the app, Gemini/YouTube keys.

---

## 7. Change log (newest first)
- **2026-11-30 22:15 IST** — Branch `integration` = `flutter-api-integration` + `backend` merged.
  Rule used: `backend/` = exactly the `backend` branch (real API; teammate stub + its old web
  build in backend/app/static removed; real backend serves `static/web` + `saathi.apk`), `app/` =
  exactly `flutter-api-integration` (backend's placeholder app/lib/models/contact.dart dropped),
  root deploy/docker/docs/README from `backend` (+ Flutter section), `.gitignore` combined.
  Deploys still go from the `../digital-saathi-backend` worktree until `integration` is merged.
- **2026-11-30 22:00 IST** — "Ruko" everywhere Saathi listens: `isStopCommand` (whole answer is
  stop + filler words: ruko/bas/band karo/rehne do/wapas jao/रुको; "bas pahunch raha hoon" is not)
  -> `_stopByVoice` -> `home(quiet: true)`: says "ruk gaya", then only waits for "Saathi"/haan.
  Checked in processUserQuery (listening + follow-ups), confirm, lessons, home wait loop.
  Setup forms: ruko stops the questions; "peeche/wapas" on contacts -> `backToProfileSetup`
  (profile fields keep setupName/Age/Language; only empty fields are asked). Contacts: fixed
  cards — 1 money decisions (required), 2 family (required), more optional (empty ones skipped);
  no role dropdown; voice asks name -> number -> relation one by one, intro first; Save says
  what is missing. Contacts screen has a "Peeche" button. Test: stop_command_test.
- **2026-11-30 21:45 IST** — Setup screens by voice (profile + contacts). `services/voice_form.dart`
  (pure parsers: cleanName, parseAge, parsePhone, relationIn/cleanRelation, parseLanguage,
  speakablePhone; Devanagari + Devanagari digits). Controller `askByVoice(question)` (speak,
  listen once, '' = silence, null = stopped), `voiceFormPrompt`, `stopVoiceForm`,
  `parseContactSpeech` (local first, hosted /contact/parse fallback for numbers said in words).
  Screens use `_VoiceFormMixin`: auto-starts (hands-free), "Bolkar bhariye" / "Main khud likhunga"
  button, tapping a field stops it. Profile: name -> age -> language -> read-back. Contacts:
  name+number in one answer -> missing parts -> relation -> read-back -> "aur jodna hai?" -> save.
  Fields stay editable. Test: voice_form_test.
- **2026-11-30 21:30 IST** — Hands-free home LOOP: silence on the auto-listening screen ->
  home, asks once "Kya aap kuch poochna chahte hain?" (`HiHome.readyQuestion`), then listens
  quietly in a loop (`_waitForReady`, max 25 rounds ~3 min, `homeWaiting` shows a hint).
  `parseReadyAnswer`: short haan/taiyaar/"Saathi" -> listening screen (`_listenForCommand`,
  silence loops back), a whole command -> processed directly, short nahi/baad mein -> stop.
  Test: ready_answer_test.
- **2026-11-30 21:20 IST** — Lessons by voice: after each step is spoken the app listens
  (`_speakLessonLine` -> `_sayThenListenLesson`, `parseLessonCommand` -> `LessonCommand`):
  aage/agla/fir/ho gaya/haan = next, phir se/dobara/samjha nahi = repeat, peeche = back
  (`previousStep`), video, bas/band/ruko = home. One spoken re-prompt on an unclear answer,
  silence = wait for buttons, off in SIMULATE_VOICE. Lesson-done screen: haan = open Messages /
  done, phir se = restart. /api/ask lessons now end with praise + home (no "try in Messages").
  Hints on screen (`HiLesson.voiceHint`, `HiLessonDone.voiceHint`). Test: lesson_command_test.
- **2026-11-30 21:15 IST** — Accessibility guide in the demo Messages/Dialer apps (web), native
  Flutter, no iframe. `widgets/guide_highlight.dart`: finds a button by its ACCESSIBLE NAME
  (label/tooltip) in Flutter's semantics tree (`ensureSemantics`, re-checked every 250 ms) and
  draws a pulsing amber ring + "👇 Yahan dabaiye" over it (IgnorePointer, taps pass through).
  Controller `guideTarget` + `_guide(target, line)` speaks each step (`StringsHi.guide`):
  Messages: green "Bhejein" -> "Saathi par wapas jaayein". Dialer: "Call" (tooltip) -> red
  "Call kaatein" (`demoCallEnd`, `demoCallEnded`) -> back. `returnFromDemo` now praises
  ("Shabash! Aapne khud …") and goes home (`home(say:)`), instead of the teach card. Android
  native path unchanged. Test: `test/guide_highlight_test.dart`. Uncommitted, awaiting user test.
  Rect fix: apply ALL semantics transforms (physical px), then divide by devicePixelRatio
  (skipping the root transform drew the ring in the wrong place). Widget tests 3/3 pass.
- **2026-11-30 20:45 IST** — Web: spoken "haan" on a YouTube/Maps/Google confirm now TRIES to
  open the tab and says "agar nahi khula, to Haan button dabaiye" (Chrome blocks untapped pop-ups
  unless the site is allowed; url_launcher cannot detect the block). Demo machines: allow pop-ups
  for localhost and the run.app domain. Android has no such limit.
- **2026-11-30 20:40 IST** — Hands-free home (`Round2Config.handsFree`, dart-define HANDS_FREE,
  default on): home greets then listens without a tap; silence or no mic -> idle home (no error);
  no auto-listen after opening YouTube/Maps in another tab (`home(listen: false)`). Chrome blocks
  speech OUTPUT before the first click (greeting may be silent on a cold reload); listening works
  once mic permission is granted. Not committed (user testing).
- **2026-11-30 20:35 IST** — Voice confirmation on the confirm screen ("haan/ji/theek hai" yes,
  "nahi/mat" no — checked first, "badlo" edit; Devanagari too; buttons stay; web links still need
  the Haan TAP because browsers block untapped tabs). Bug fixed: the answer to "Kya sandesh bhejna
  hai?" was glued onto the first sentence and re-classified (Meena message -> Maps). Now
  `AskAgain.intent` remembers the action and `_answerFollowUp` uses the answer directly as the
  message / search text (after a money-guard check of the answer alone). 0.7 s gap between mic
  sessions. Not committed yet (user testing first).
- **2026-11-30 20:20 IST** — First live voice run showed: hi-IN speech recognition returns
  DEVANAGARI ("प्रिया"), so the Roman-only ContactMatcher matched nothing. Fixed: ContactMatcher
  transliterates Devanagari (both sides) + fuzzy match for 5+ letter words (never beti~beta), and
  returns the exact words matched (`phraseFor`), which are sent as `contact`. New `ContactNotSaved`
  result: a name the backend heard but not in saved contacts -> error screen "<Name> aapke contacts
  mein nahi hai" (also for an unknown name answered to "Kisko?"). Voice: a late "done" from the
  previous mic session no longer ends a follow-up instantly; empty follow-up answer re-asks once.
  Debug-only `[Saathi]` flow logs in the controller (never the words said).
- **2026-11-30 20:05 IST** — Backend redeployed from `backend` (health has `youtube`). Flutter
  integration committed on `flutter-api-integration` (d36191d). **Live 21/21 + offline 50/50 pass.**
  Lesson learned: VS Code branch switches discarded uncommitted Flutter edits twice — commit or
  `git stash` before switching. `gcloud` lives in `~/Downloads/google-cloud-sdk`
  (`source ~/Downloads/google-cloud-sdk/path.zsh.inc` if a terminal can't find it).
- **2026-11-30 19:45 IST** — (resolved 20:05) Live Flutter tests vs hosted API: **17 pass, 4 fail**, all from the undeployed `/ask` rebuild (422 on `output_text_lang`) and missing `phone_setting` intent. App fell back to the built-in lesson as designed. Fix = redeploy from the `backend` worktree. Added `app/dart_test.yaml` (`live` tag).
- **2026-11-30 19:42 IST** — Offline Flutter tests run on Shashank's Mac: **50/50 pass** (profile store + API client). Live tests pending backend redeploy.
- **2026-11-30 20:00 IST** — Flutter tests added (see "Flutter tests"). Fixed: a phone-setting
  answer with no steps (AI off) no longer becomes NotUnderstood / an empty lesson. Found: live
  server is revision 00002 (old /ask) -> redeploy from the `backend` branch worktree needed.
- **2026-11-30 19:30 IST** — Branch `flutter-api-integration`: Flutter app now talks to the
  hosted API (see section 4 status). No backend changes, no merge yet (user's choice: integrate
  the UI with the hosted API first, merge branches later).
- **2026-11-30 18:30 IST** — Pulled `main`: teammate's Flutter app + stub backend + web build
  (commit 15a9afc, branched from the initial commit). Found: branches unmerged; app/backend
  contract mismatch; `.secrets/` no longer ignored -> re-added to `.gitignore` (uncommitted).
  Created this file.
- **2026-11-30 02:00–03:00** — `/api/ask` rebuilt (phone settings + Gemini steps, Saathi lessons
  in en/hi/hinglish + official videos, app how-tos, money topic block); `/understand` gained
  `phone_setting`; 24 h TTL cache. Committed on `backend`, **NOT deployed** (live revision 00002,
  01:53, has X-API-Key auth but the OLD /ask: it rejects `output_text_lang` with 422).
- **2026-11-30 00:00–02:00** — Cloud Run deploy, smoke test, contact parse fixes (article "ek",
  name patterns, country guessing), `/scam-check` simplified to text + allowed + reason_text.
- **2026-11-29** — Backend restructure (api/services/schemas/utils/core), sentence-transformer
  intent with masking, near-tie rule, unknown group, required words, nearest-example voting.
