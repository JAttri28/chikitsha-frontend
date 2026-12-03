# Development setup

These instructions describe the inspected checkout. It contains Flutter Web and Android host projects, Dart/Flutter source, tests, `pubspec.yaml`, and the tracked `pubspec.lock`.

## Requirements on Windows

- Windows 10 or later.
- Flutter SDK installed and available on `PATH` (Dart is included with Flutter).
- Git, if you plan to clone or contribute.
- Google Chrome for Chrome preview.
- Android Studio, Android SDK command-line tools, and an Android emulator or USB-connected device for Android.

Check the installed tools from PowerShell:

```powershell
flutter --version
dart --version
flutter doctor -v
```

Use the Flutter SDK version compatible with the Dart constraint in `pubspec.yaml` (`>=3.3.0 <4.0.0`). Flutter's bundled Dart version is used when invoking `dart`.

## Get the source and dependencies

If you have not already cloned the project, clone it using the repository URL supplied by its owner. Then open PowerShell in the checkout:

```powershell
cd "S:\Swasthyasetu\swasthyasetu"
flutter pub get
```

`pubspec.lock` is committed to make dependency resolution reproducible. Do not delete it or regenerate it casually; review and commit intentional lockfile updates with dependency changes.

## Chrome preview

Install Google Chrome, confirm it is visible to Flutter, and run:

```powershell
flutter devices
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8001/api/v1
```

The `web/` directory contains the standard Flutter host scaffold. To serve the app without Chrome's integrated debugging workflow, if Flutter lists the web-server device, run:

```powershell
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8787
```

Open the printed local URL in a browser. Web-server mode does not provide the same integrated browser debugging workflow as the Chrome device.

## Start the backend

From the project root, start the intended Compose project and verify its
liveness and readiness endpoints:

```powershell
cd Backend
docker compose -p swasthyasetu-new -f compose.yaml up -d --build
docker compose -p swasthyasetu-new -f compose.yaml ps
Invoke-WebRequest http://127.0.0.1:8001/health
Invoke-WebRequest http://127.0.0.1:8001/ready
cd ..
```

The backend listens on container port `8000`, published as host port `8001`.
`/health` checks liveness; `/ready` also checks PostgreSQL and Redis. Normal
startup does not apply database migrations. See [INTEGRATION.md](../INTEGRATION.md)
for API URL, CORS, and production HTTPS details.

## Android emulator or device

1. Install Android Studio and, from its SDK Manager, install an Android SDK platform and the required build tools.
2. Create and start an emulator in Device Manager, or enable developer options and USB debugging on a connected device.
3. If prompted by Flutter, accept Android SDK licenses:

   ```powershell
   flutter doctor --android-licenses
   ```

4. Verify Flutter sees the target:

   ```powershell
   flutter devices
   ```

5. Confirm the Android host is available and run on an emulator. Android
   emulator requests must use the host alias `10.0.2.2`; the emulator's own
   `localhost` does not refer to Windows:

   ```powershell
   flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1
   ```

   A physical device must use a reachable backend host or a trusted HTTPS URL.
   Local HTTP is enabled only for debug builds and should be used only on a
   trusted private development network. Release builds require HTTPS:

   ```powershell
   flutter run -d <device-id> --dart-define=API_BASE_URL=http://<REACHABLE_HOST>:8001/api/v1
   flutter build appbundle --release --dart-define=API_BASE_URL=https://YOUR_PRODUCTION_DOMAIN/api/v1
   ```

   Android execution still requires the SDK tools and a connected emulator or
   device. In the previously inspected environment, Android command-line tools
   and SDK licenses were not available/accepted.

## On-device multilingual speech

The Android and iOS voice flows use `whisper_flutter_new`/whisper.cpp with the
multilingual **small** model (`ggml-small.bin`), not an English-only model. On
the first native transcription, SwasthyaSetu downloads the 487,601,967-byte
model from the pinned Hugging Face repository revision
`5359861c739e955e79d9a303bcbc70fb988958b1` and verifies SHA-256
`1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b` before
making it available to whisper.cpp.

The verified model and a small version/status JSON file are stored in the
platform's private application-support directory. Interrupted downloads retain
a `.part` file and resume with HTTP Range requests. During a download, the voice
control shows progress and can cancel; a later retry resumes the partial file.
The app checks available device storage before downloading (up to 600 MiB is
reserved for installation). The model is not committed to Git and persists
across app and device restarts unless app data is cleared.

The small model is selected as requested; no silent fallback is made. If it
does not initialize or perform acceptably on a target device, compare the
multilingual base (about 142 MiB) and tiny (about 74 MiB) models on that same
device before choosing a replacement. Their smaller size does not establish
equivalent transcription quality or latency.

Recorded speech is transcribed locally and the audio file is deleted afterward.
The transcript remains a draft for review; sending it to the Health Agent still
requires the existing user action and patient AI consent. New Health Agent
responses use the selected English or Hindi TTS voice and autoplay when that
voice is available on the device.

Flutter Web uses its separate Transformers.js Whisper-base browser cache for
English and Tamil; its Hindi route uses the existing local Shruti model. These
browser models are separate from the native whisper.cpp small model.

## Format, analyze, and test

Run the requested project checks from the root:

```powershell
dart format .
flutter pub get
flutter analyze
flutter test
```

The tests cover API URL configuration, login request and response behavior,
login success and failure navigation, session handling during outages, and
referral attendance and consultation state transitions. They do not replace
validation against a deployed production service.

## Troubleshooting

- **`flutter` or `dart` is not recognized:** add the Flutter SDK `bin` folder to `PATH`, reopen PowerShell, and rerun `flutter doctor -v`.
- **Chrome is not listed:** install Chrome and restart Flutter tooling; `flutter devices` should show the `chrome` target.
- **Web is reported as unconfigured:** confirm the tracked `web/` directory is present and run `flutter pub get` before retrying.
- **No Android device is listed:** resolve Android Studio/SDK issues shown by `flutter doctor -v`, start an emulator or connect an authorized device, and run `flutter devices` again.
- **Android build tools are missing:** install the SDK platform/build tools in Android Studio, accept SDK licenses, and rerun `flutter doctor -v`.

Do not put real patient data, credentials, signing keys, or API secrets in the repository. Android signing configuration and local SDK paths must remain local and untracked.
