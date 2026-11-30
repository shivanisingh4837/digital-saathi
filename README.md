# Digital Saathi — Round 2 prototype

This copy adds the Round 2 flow while preserving the existing project folder. The splash screen remains first, followed by profile setup (name, age, and language), contact setup, then the voice and text home screen.

## Run the web prototype

From the project root, run:

```sh
docker compose up --build
```

Open <http://localhost:8000> in Chrome or Edge and allow microphone access. The web prototype opens its in-project demo Messages and Dialer when the user confirms a message or call. Sending a demo message or starting a demo call only changes the prototype screen; it does not contact anyone.

## Run locally without Docker (Windows)

The built Flutter web app is served by FastAPI, so Python is enough to try the current prototype:

```powershell
cd backend
py -3.13 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python -m uvicorn app.main:app --host 127.0.0.1 --port 8010
```

Open <http://127.0.0.1:8010>. If you change Flutter code, rebuild the web bundle using the command below before restarting FastAPI.

The prototype matches spoken names against contacts saved locally in Flutter. It sends the matched contact's ID, name, and relation to `/api/understand`; it never sends the phone number. On Android, a confirmed message opens the system SMS/Messages app with a draft, and a confirmed call opens the system dialer. Configure `API_BASE_URL` for a physical Android device so it can reach the development machine, for example:

```sh
cd app
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

Replace the address with the host machine's LAN IP. Android emulator builds default to `10.0.2.2:8000`.

## API

- `GET /api/health` reports service status.
- `POST /api/understand` classifies a Hindi/Hinglish request using local rules and returns message, call, lesson, or money-protection guidance.

## Backend checks

From the project root:

```sh
python -m pytest backend/tests
```

## Rebuild the web bundle

With Flutter installed:

```sh
cd app
flutter pub get
flutter analyze
flutter build web --release --output ../backend/app/static
```

Optional hosted illustration URLs are compile-time settings. Supply `MESSAGE_DEMO_IMAGE_URL` and/or `DIALER_DEMO_IMAGE_URL` with Flutter's `--dart-define` when building. The app uses its built-in illustration if a value is omitted or the image cannot load.
