# Saathi demo phone apps

One Flutter project that installs **two apps** on Android:

| App | Opens for | Shows |
| --- | --- | --- |
| **Saathi Messages** | `saathimessages://compose?to=&name=&relation=&body=`, `sms:`, `smsto:` | Chat with the contact, message already typed, Send button |
| **Saathi Dialer** | `saathidialer://call?to=&name=&relation=`, `tel:` | Contact + number, Call button, pretend call with timer |

Nothing is ever really sent or dialled (no SMS/CALL permissions). Every screen has a "DEMO" strip, and
"Digital Saathi ne khola" shows when Saathi opened the app. "Saathi par wapas jaayein" returns to Saathi.

## Run

With an Android phone or emulator connected:

```sh
cd demo_apps/saathi_phone
flutter pub get
flutter run          # installs both "Saathi Messages" and "Saathi Dialer"
```

Each app also has its own icon and works on its own: Messages opens to a sample inbox, Dialer to a keypad.

Web preview (`flutter run -d chrome --web-port 8090 --release`): open `/?app=messages` or `/?app=dialer`,
and add `&to=%2B919876543210&name=Rahul&relation=Beta&body=Namaste` to simulate Saathi opening them.

Digital Saathi integration (opening these apps from `app/` via `saathimessages://` / `saathidialer://` links)
comes separately.

Test without Saathi:

```sh
adb shell am start -a android.intent.action.VIEW -d "saathimessages://compose?to=%2B919876543210&name=Rahul&relation=Beta&body=Namaste"
adb shell am start -a android.intent.action.VIEW -d "saathidialer://call?to=%2B919876543210&name=Rahul&relation=Beta"
```
