# Digital Saathi API contract

The Flutter app and the backend meet here. If a field changes, update this file in the same commit.
All endpoints accept and return JSON. Unknown request fields are rejected (HTTP 422).

## Authentication

Every `/api/*` endpoint except `/api/health` needs the header:
```
X-API-Key: <key>
```
- The key is in `.secrets/api_keys` (git-ignored, created by `scripts/deploy_cloudrun.sh`) and set
  on the server as `API_KEYS`. The Flutter build gets it via `--dart-define=API_KEY=...`
  (`scripts/build_web.sh` does this).
- Missing or wrong key -> 401 `{"error": "unauthorized", "detail": "missing or invalid API key", "field": null}`.
  The key is checked before the body, so outsiders learn nothing about the request format.
- No `API_KEYS` set (local development) -> no check.
- A key inside an APK or web build can be extracted by a determined person. It stops scanners,
  bots and casual use; the per-IP rate limit and the Cloud Run instance cap (max 3) bound what a
  leaked key can cost. Rotate: `new,old` in `.secrets/api_keys` -> deploy -> ship new APK -> `new` -> deploy.

## POST /api/understand

Request (`text` and `language` required and must not be empty; `contact` optional):
```json
{ "text": "Priya ko bolo ki main kal subah aaunga", "language": "hinglish", "contact": "Priya" }
```
- `contact`: send it only when the app's ContactMatcher found a saved contact in the text. Value = the
  matching words **exactly as they appear in `text`** (e.g. "Priya", "Sharma ji", "beti"). Leave it out
  (or null) when nothing matched. Never send phone numbers.
- When `contact` is sent and found in `text`, the backend removes it before intent detection, so the
  sentence transformer only sees the action, and cuts the message around it (works for
  "Priya ko bolo ki ..." and for "... , Priya ko bata do").
- When `contact` is not found in `text`, it is ignored and the backend finds the name itself.
- Empty `text` or `language` -> HTTP 400:
  `{ "error": "invalid_input", "detail": "text is required", "field": "text" }`
- Missing field -> HTTP 422 (`validation_error`). `language` is checked but not used for processing yet.

Response:
```json
{
  "intent": "message",
  "confidence": 1.0,
  "contact_name": "Priya",
  "contact_source": "app",
  "message": "main kal subah aaunga",
  "query": null,
  "maps_mode": null,
  "money_kind": null,
  "matched": null,
  "needs": null,
  "suggest_alert": false,
  "reason": null,
  "source": "rules"
}
```

- `intent`: message | call | video_call | send_photo | send_voice | youtube | search | maps |
  read_aloud | scam_check | add_contact | how_to | money_blocked | unknown
- `contact_source`: `app` = the contact the app sent (the app already holds that contact),
  `text` = name found by the backend (the app matches it against saved contacts), null = no contact
  for this intent (e.g. youtube).
- `needs`: contact | message | query. The app asks the elder in its own words.
- `phone_setting` ("wifi chalu karo", "awaaz badhao"): `setting` (wifi | bluetooth | mobile_data |
  volume | brightness | torch | font_size), `action` (on | off | up | down | open), `open_settings`
  (Android Settings action). The app confirms, opens the screen, and calls `/api/ask` for the steps.
  A message to a contact that mentions Wi-Fi stays a message.
- `money_blocked`: `money_kind` = send_money | otp_share | bank_details | payment_app,
  `suggest_alert` = true. The app shows the block screen and alerts the money decision person.

## POST /api/scam-check

Is a text OK to show or read aloud to the elder?

Request:
```json
{ "text": "abe oye kamine", "output_text_lang": "hinglish" }
```
`output_text_lang` (required): en | hi | hinglish (also accepts english, hindi; any case).

Response (not allowed):
```json
{
  "text": "abe oye kamine",
  "allowed": false,
  "reason_text": "Yeh text add nahi ho saka kyunki isme gaali-galoch hai."
}
```

Response (allowed):
```json
{ "text": "Papa main kal subah 9 baje aaungi", "allowed": true, "reason_text": null }
```
- `text` is always the same text, unchanged. The app must check `allowed` before showing or
  speaking it.
- `reason_text`: only when `allowed = false`; says which rule was broken (threat, sexual content,
  hateful content, abusive language) in `output_text_lang`. Wording:
  `backend/app/data/blocked_text_messages.yaml`. Rules: `backend/app/data/keywords/content.yaml`.
- Errors: empty `text` or `output_text_lang` -> 400 `invalid_input`; unknown language -> 400
  `unsupported_value` (`detail` lists the accepted values); missing field or extra field -> 422.

## POST /api/contact/parse

Request (second call adds `country_hint` after Saathi asked "kis desh ka hai?"):
```json
{ "text": "Sharma ji ka number jodo nau aath saat chhe paanch chaar teen do ek shunya", "country_hint": null }
```

Response:
```json
{
  "valid": true,
  "name": "Sharma Ji",
  "phone_e164": "+919876543210",
  "country": "IN",
  "readback": "98765, 43210",
  "needs": null,
  "country_guessed": false
}
```
- `needs`: number (ask again) | country (the `country_hint` name was not recognised) | contact
  (number valid, ask the name).
- How the country is decided, in order:
  1. Number has a country code ("plus ek ...", "+1...", "00...") -> that country.
  2. `country_hint` given -> that country (number not valid there -> `needs = number`).
  3. 10 digits starting 6-9 -> India.
  4. Otherwise **guessed**: the first country in `countries.yaml` `guess_order` (US, CA, GB, AE, ...)
     where the number is valid, then any other country. `country_guessed = true`: the app should read
     the country back ("America ka number ... sahi hai?") and, if wrong, call again with `country_hint`.
  5. Valid nowhere -> `needs = number`.
- `name` comes only from a clear pattern: "<name> ka number / ka contact" or "<name> naam se".
  Otherwise `name = null` and `needs = contact` (the app asks), never a guess.
- "ek" right next to written digits is the article ("mujhe ek 9876543210 ...") and not the digit 1;
  in a fully spoken number ("nau aath ... ek shunya") it is still 1.
- Empty `text` -> 400 `invalid_input`. Logs never contain the number or the name.

## POST /api/ask

"Kaise karte hain?" -> steps and/or the official video. **Flutter calls this itself**, e.g. as
soon as `/api/understand` returns `phone_setting` or `how_to`, while it asks the elder to confirm,
so the answer is ready when they say "haan".

Request:
```json
{
  "question": "wifi kaise chalu karte hain",
  "output_text_lang": "hinglish",
  "device": { "manufacturer": "samsung", "model": "SM-A155F", "android_version": "14" }
}
```
- `output_text_lang` (required): en | hi | hinglish (also english, hindi).
- `device` (optional, from `device_info_plus`): only used for phone-setting steps.

Response (phone setting):
```json
{
  "kind": "phone_setting", "task": "wifi", "action": "on", "title": "Wi-Fi chalu karna",
  "steps": [ { "n": 1, "text": "..." }, { "n": 2, "text": "..." } ],
  "open_settings": "android.settings.panel.action.WIFI",
  "video": null, "cached": false, "source": "ai",
  "money_kind": null, "suggest_alert": false, "reason": null
}
```
Response (Saathi lesson + official video):
```json
{
  "kind": "saathi_lesson", "task": "send_photo", "title": "Photo bhejna",
  "steps": [ { "n": 1, "text": "Saathi se boliye: Priya ko photo bhejo." } ],
  "video": { "kind": "video", "url": "https://www.youtube.com/watch?v=...", "video_id": "...",
             "title": "...", "channel": "@WhatsApp" },
  "source": "fixed"
}
```

| `kind` | What it means | What the app does |
|---|---|---|
| `phone_setting` | Wi-Fi, Bluetooth, mobile data, volume, brightness, torch, text size | Open `open_settings` (Android intent action; null = none, e.g. torch), read `steps` |
| `saathi_lesson` | How to do it **with Saathi** (fixed, reviewed) | Read `steps`; offer `video` if present |
| `app_howto` | App task Saathi can't do (WhatsApp status, block, group, location) | Play `video` |
| `money_blocked` | Any money / OTP / bank / payment-app question | Block screen + alert the money decision person |
| `unknown` | Nothing matched | "Family se poochiye" |

- `steps` for `phone_setting` are written by Gemini for that phone (`source: "ai"`) and cached
  for 24 h per (setting, action, brand, Android version, language). Gemini gets ONLY the setting,
  action, phone and language, never the question. No key / AI error -> `steps: []`,
  `source: "none"`, `open_settings` still set.
- `video.kind`: `video` = one official video; `channel_search` = search page on the official
  channel (no YouTube key, or nothing found).
- Errors: empty `question` / `output_text_lang` -> 400; unknown language -> 400 `unsupported_value`.

## GET /api/health

```json
{ "status": "ok", "version": "0.1.0", "intent_mode": "embeddings", "model": "ready", "llm": "off" }
```

## Errors

Errors are plain and machine-readable. The app decides what to show or say to the user.

**Wording.** Responses carry codes and data (`intent`, `needs`, `money_kind`, `valid`), and the
Flutter app owns the lines it shows or speaks. One exception: `/api/scam-check` returns
`reason_text` in the requested `output_text_lang`. Lesson step `text` is content, not UI wording.

```json
{ "error": "invalid_input", "detail": "text is required", "field": "text" }
```

| HTTP | `error` | When |
|---|---|---|
| 400 | `invalid_input` | A required value is empty (`field` says which) |
| 401 | `unauthorized` | Missing or wrong `X-API-Key` |
| 400 | `unsupported_value` | A value is not one of the accepted options (`detail` lists them) |
| 413 | `request_too_large` | Body larger than `MAX_BODY_BYTES` |
| 422 | `validation_error` | Missing field, wrong type, unknown field, too long (`field` says which) |
| 429 | `too_many_requests` | More than `RATE_LIMIT_PER_MINUTE` calls from one IP |
| 500 | `server_error` | Unexpected failure |
