# Chikitshaa Flutter ↔ FastAPI integration

The demo-only authentication and in-memory role workspaces have been replaced with API-backed login and role-specific backend views.

## Run and configure connectivity

The app uses one `API_BASE_URL` configuration for all API services. The value
must be an absolute URL ending in `/api/v1`, with no embedded credentials or
query parameters. Defaults are `http://127.0.0.1:8001/api/v1` for Flutter Web
and `http://10.0.2.2:8001/api/v1` for Android emulators. Set
`--dart-define=API_BASE_URL=...` to override them; invalid values are reported
instead of silently falling back to another server. Release builds require
HTTPS.

Start the backend from the `Backend` directory using the intended Compose
project name:

```powershell
cd Backend
docker compose -p swasthyasetu-new -f compose.yaml up -d --build
docker compose -p swasthyasetu-new -f compose.yaml ps
Invoke-WebRequest http://127.0.0.1:8001/health
Invoke-WebRequest http://127.0.0.1:8001/ready
```

The backend host port is `8001` (container port `8000`). `/health` is a
liveness check; `/ready` checks PostgreSQL and Redis without returning
connection details. The database host port is `5433` (container port `5432`).
Routine app startup does not require running migrations.

Examples (the app defaults to the local API at port `8001`; pass
`API_BASE_URL` to override it):
From the Flutter project root, run Web or an Android emulator with the matching
host address:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8001/api/v1
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1
```

For a physical Android device, use a reachable backend host address or a
trusted HTTPS API URL. Local HTTP may be used only for a debug build on a
trusted private development network; do not send credentials over an
unprotected network. The Android emulator's `10.0.2.2` address is not usable
from a physical phone.

```powershell
flutter run -d <device-id> --dart-define=API_BASE_URL=http://<REACHABLE_HOST>:8001/api/v1
flutter build appbundle --release --dart-define=API_BASE_URL=https://YOUR_PRODUCTION_DOMAIN/api/v1
```

For iOS Simulator, `127.0.0.1` reaches the Mac running Flutter. For a physical
phone, pass the development machine's LAN IP, for example
`--dart-define=API_BASE_URL=http://192.168.1.20:8001/api/v1`. The phone and
development machine must share a network. Do not use plain HTTP for production.
For a deployed Flutter Web build, use the same production URL:

```powershell
flutter build web --release --dart-define=API_BASE_URL=https://YOUR_PRODUCTION_DOMAIN/api/v1
```

In production, set `CORS_ALLOWED_ORIGINS` to the exact deployed web origin(s);
do not use wildcard origins with credentials. Localhost development origins
are accepted only under the development/test policy.

For web voice capture and translation, use Chrome or Edge at `localhost` or an HTTPS origin. Hindi speech uses the offline Shruti Hindi/Hinglish model, which writes Hindi in Devanagari and English words in Latin script. English and Tamil use Whisper with the selected language forced; auto-detection remains available and may misidentify noisy or mixed speech. First use downloads the selected speech and translation models; after they are cached, transcription and translation run on-device without internet while the local app and API remain available. Shruti's browser engine files are included under `web/condition_needle` under Apache-2.0; the 29.5 MB model downloads on first Hindi transcription and is cached by the browser.

## Native patient voice descriptions

The patient Overview and Records tabs show saved condition descriptions and a voice-description control. Android, iOS, and supported web browsers record WAV audio locally, transcribe it with multilingual Whisper, and send only the reviewed text to the API. Temporary audio is deleted after transcription; it is not uploaded.

On first use, Whisper downloads its model (about 140 MB) using an internet connection; on-device translation downloads required language models over Wi-Fi. Speech recognition and translation run offline after the models are available. Translation targets are English, Hindi, and Tamil. If the detected source language is not supported by ML Kit translation, the patient app stores an offline Whisper-to-English fallback for care-team translation. Saving and sharing a statement still requires an API connection.

On web, transcription and care-team translations run in the browser with multilingual ONNX models cached by the browser. First use needs internet to download the models and Transformers.js runtime. Later audio and text processing run on-device without sending patient content to a speech or translation service. Keep using the same browser origin so its model cache is reused. Saving a statement or translation still requires the local API.

Android requires API 23 or later and microphone permission. iOS requires 15.5 or later and microphone permission. Start the backend with the Compose commands above. Run a native app with:

```bash
flutter run -d emulator-5554
flutter run -d ios
```

Patient statements are stored as clinical records. Patients can create and read their own statements; assigned ASHA workers and doctors with an active patient access grant or appointment can read them and save translations from the patient's health record. ASHA and doctor dashboards link directly to their patient lists and condition records.

## Implemented API-backed flows

- Login, access-token refresh, logout, account activation, password-reset request and confirmation.
- Backend-derived user role from `GET /users/me`; the frontend no longer allows users to choose a role or use demo shortcuts.
- ASHA: ASHA profile, assigned-patient list, patient registration with consent, appointments, vitals recording and patient messaging.
- Doctor: authorized patient list, appointments, appointment status updates, consultation creation and prescription creation/finalization.
- Patient: dashboard, appointments, prescriptions, treatment history, messages, and voice-described condition statements.
- Admin: statistics, searchable role-filtered user list and safe account profiles; ASHA/doctor creation; allowlisted profile updates; account activation/deactivation; doctor verification; audit log; doctor access grant listing, granting and revocation.

## Backend gaps / workflow constraints discovered

- There is no ASHA dashboard aggregate endpoint; the overview currently displays the ASHA profile.
- There is no API to list doctor profile IDs or verified doctors. The appointment form therefore accepts an optional doctor profile UUID; the backend can reject scheduling if access has not been granted.
- Admin user results include safe doctor, ASHA and patient identifiers/profile summaries needed for operational administration. Patient clinical records remain unavailable to Admin routes.
- Doctor access grant creation requires an active verified doctor and follows the existing clinical registration-consent policy (revoked consent blocks access). Grant expiry and revocation state are visible; active duplicate grants are rejected.
- No ASHA follow-up listing/completion endpoint is present in this backend archive. Follow-up management from the old local demo was removed rather than pretending it is persisted.
- Report upload exists in the backend, but a file-picker/upload UI has not yet been added to this first integration pass.
- Patient report listing requires a patient UUID and a generic patient-report route; the current patient workspace still needs a follow-up refinement to load reports using the dashboard's patient ID.
- The API has no separate `ADMIN` patient clinical-record endpoint. Admin screens are restricted to operational administration and do not expose clinical data.
- Local FastAPI CORS allows localhost origins when `APP_ENV=development` or `test`; deployed frontend origins must be added to `CORS_ALLOWED_ORIGINS`.
- There is no `/asha/dashboard` or `/doctor/dashboard` route. ASHA overview uses `/asha/profile`; doctor overview uses `/doctors/appointments`.

## Security and runtime notes

- Access and refresh tokens are stored with `flutter_secure_storage`.
- The backend remains authoritative for roles, record-level permissions, doctor verification, patient assignments and access grants.
- Activation/reset tokens are not displayed or stored by the frontend.
- The browser secure-storage implementation should be served from HTTPS in deployed environments; localhost is suitable for local development.
- Configure CORS on FastAPI for the exact frontend origin.
- Set the backend's real secrets and providers only in the backend environment. Never put backend `.env` values in Flutter or commit them.

## OpenSMS OTP login

- Active phone OTP request and verification endpoints are
  `POST /api/v1/auth/otp/request` and `POST /api/v1/auth/otp/verify`.
- Flutter sends the phone number to FastAPI and never calls OpenSMS.
- OpenSMS is called only by FastAPI, using `OPENSMS_BASE_URL`,
  `OPENSMS_API_KEY`, `OPENSMS_TIMEOUT_SECONDS`, and `OPENSMS_ENABLED`.
- New OTP hashes use the dedicated `OTP_HMAC_SECRET`; state without a hash
  version remains verifiable with the legacy JWT-derived HMAC until it expires.
- OTPs expire after five minutes, permit five verification attempts, and have
  a 60-second resend cooldown. Redis tracks temporary OTP state and rate
  limits; OTP requests fail closed with HTTP 503 if Redis is unavailable.
- OTP request limits are five per phone number and ten per IP in a rolling
  15-minute window. Cooldown and request-limit responses include the remaining
  wait time.
- ADMIN accounts remain password-only. ASHA and Doctor accounts require active,
  activated profiles; patients require an active account, ASHA registration,
  and a current ASHA assignment.
- Authentication, access/refresh sessions, account eligibility, and OTP
  verification are handled by FastAPI. The backend sends OTPs through its
  selected SMS provider; Flutter has no Firebase authentication dependency.

The verified request contract is `POST /sms/` with HTTPBearer authorization
and JSON `number`/`text` fields. The verified Tailscale base URL is
the phone's locally configured Tailscale IP on port `9292`; do not commit a
device-specific address. A TCP-only check from the running backend container
connected to the phone; this does not prove SMS delivery. A 2xx
response is treated only as request acceptance, not a delivery receipt.
Timeouts and upstream 5xx responses remain delivery-uncertain: the OTP stays
verifiable and the endpoint returns a neutral 202 response. The gateway does
not retry automatically.

OpenSMS's local API uses HTTP. Never point it at a Wi-Fi/LAN address or send
the API key over an unprotected network. Use either HTTP to the phone's
verified Tailscale IP on port `9292` while Windows, Docker, and Android are
connected to the same authenticated Tailscale network, or an HTTPS gateway
with a valid trusted certificate in front of OpenSMS. The backend rejects
HTTP gateway URLs outside Tailscale's overlay IP ranges. Never expose port
`9292` to the public internet.

Keep the API key and OTP HMAC secret in `Backend/.env` only; Compose passes
them only to the backend API container. Do not commit the local environment.
The running API backend is now enabled with these locally configured values;
worker and scheduler receive neither secret. Flutter receives neither secret.

## Validation status

Local connectivity verification:

- Intended Compose backend: `swasthyasetu-new-backend-1`, host port `8001` to
  container port `8000`; `/health` returned `200`, and `/ready` returned
  `200` with database and Redis ready.
- `POST /api/v1/auth/login` is registered. A credential-free empty JSON body
  returned `422` request validation; no real credentials were submitted.
- CORS preflight from `http://127.0.0.1:8787` returned `200` with that exact
  origin allowed. `OPENSMS_ENABLED` remained `false`.
- Backend suite: 118 tests passed. Flutter suite: all tests passed.
- `flutter analyze` reports two existing info-level `RadioListTile` deprecation
  diagnostics in `lib/features/home/home_screen.dart`; no connectivity-related
  diagnostics were reported.
- The Android emulator was offline during verification. Physical-device
  connectivity and login with a real account were not tested. Login success,
  invalid credentials, outage handling, and session preservation are covered
  by synthetic regression tests. Never use real OTPs or account credentials
  as a connectivity check.

OpenSMS readiness recheck (2026-11-29):

- The Compose backend, PostgreSQL, Redis, worker, and scheduler are healthy.
- Backend-container TCP connectivity to the phone's Tailscale IP and port
  `9292` succeeded without making an HTTP request.
- The running API backend reports `OPENSMS_ENABLED=true`, with URL and secret
  presence validated without displaying the secret values. Worker and
  scheduler remain disabled and have empty OpenSMS/HMAC secret settings.
- Backend readiness returned `200`. The local `.env` key and running API
  container key match, contain no edge whitespace, and use the expected
  environment parsing. A single authorized OTP request later received HTTP
  `401` from OpenSMS; the user confirmed no SMS arrived. The OpenSMS app's
  current key cannot be checked through a documented read-only API endpoint,
  and Swagger authorization is browser-specific. Update the key locally before
  another test; do not use `POST /sms/` as a credential probe.
