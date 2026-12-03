# Chikitshaa

**Bridging Gaps, Building Healthier Communities.**

Chikitshaa is a Flutter application for shared care coordination across community health workers, patients, clinicians, and administrators.

> **Integration status:** The Flutter frontend now uses the supplied FastAPI backend for authentication and the supported role workflows. It is not yet validated for production clinical use. Use synthetic data until deployment, security, privacy, and clinical validation are complete.

## Project overview

Community care can involve several people and a sequence of visits, referrals, and follow-ups. Chikitshaa demonstrates how those steps might be represented in a single interface, with clear distinctions between patient-reported attendance, facility-confirmed attendance, and clinician-entered consultation documentation.

### Problem being addressed

Care teams and patients need a shared view of referral progress and follow-up work. A visit being reported by a patient is not the same as confirmation from a facility, and a confirmed visit is not the same as a completed clinical record. This demo makes those states visible while illustrating a potential coordination workflow.

### Objectives

- Demonstrate role-specific views for a community health worker, patient, doctor, and administrator.
- Show sample patient profiles, referral status, follow-up tasks, and team activity in one Flutter app.
- Make attendance source and pending clinical documentation explicit.
- Provide a small, runnable codebase for exploring the workflows; it is not intended for real patient care.

## Features

- Welcome, API-backed sign-in, account activation, and password-recovery screens.
- Welcome, authenticated sign-in, account activation, and password-recovery screens.
- Role-specific dashboards and navigation.
- API-backed patient registration, search, and profile details for supported workflows.
- Referral creation, scheduling, attendance reporting/confirmation, clinical documentation, and escalation.
- Follow-up scheduling, assignment, and completion with notes.
- Patient-facing referral timeline and sample health records.
- Supervisor overview, sample worker monitoring, and activity feed.
- A backend-backed AI Health Agent with role and consent checks.

See [docs/FEATURES.md](docs/FEATURES.md) for role-by-role screen descriptions and limitations.

## User roles

The four roles implemented by the app are:

| Role | Responsibilities shown in the demo |
|---|---|
| ASHA Worker | Register and find patients, create referrals, schedule follow-ups, and review activity. |
| Patient | View their sample care dashboard and records, view referrals and reminders, and optionally report attendance. |
| Doctor | Review referrals and patient details, confirm facility attendance, and enter consultation documentation. |
| Administrator | Manage staff accounts, verification, access grants, account status, statistics, and audit logs. Clinical access remains controlled by backend policy. |

## Application workflow

1. Open the welcome screen and select **Sign in**.
2. Enter credentials for an existing account. The FastAPI backend authenticates the account; the app does not offer demo-role shortcuts.
3. The app reads the authenticated user's role from the backend and shows only the supported role-specific workflows.
4. See [INTEGRATION.md](INTEGRATION.md) for API-backed workflows, setup commands, diagnostics, and known backend gaps.

## Technology stack

| Area | Technology |
|---|---|
| UI and application | Flutter / Dart |
| State management | `flutter_riverpod` 2.6.1 (`StateNotifierProvider`) |
| Navigation | Flutter `MaterialApp` named routes and role-specific bottom navigation |
| Tests | `flutter_test` |
| Lint rules | `flutter_lints` |

The package requires Dart `>=3.3.0 <4.0.0`. Resolved package versions are recorded in the tracked `pubspec.lock`.

## Project structure

```text
.
|-- README.md
|-- .metadata
|-- analysis_options.yaml
|-- pubspec.yaml
|-- pubspec.lock
|-- web/
|   |-- index.html
|   |-- manifest.json
|   `-- icons/
|-- docs/
|   |-- ARCHITECTURE.md
|   |-- FEATURES.md
|   |-- PROJECT_STATUS.md
|   `-- SETUP.md
|-- lib/
|   |-- main.dart
|   |-- app.dart
|   |-- core/
|   |   |-- app_theme.dart
|   |   `-- widgets.dart
|   |-- domain/
|   |   `-- models.dart
|   |-- features/
|   |   |-- assistant/
|   |   |   `-- assistant_coming_soon_screen.dart
|   |   |-- auth/
|   |   |   `-- auth_screens.dart
|   |   `-- home/
|   |       |-- home_screen.dart
|   |       `-- workspaces.dart
|   `-- state/
|       `-- app_state.dart
`-- test/
    |-- state/
    |   `-- app_state_test.dart
    `-- widget_test.dart
```

The Flutter code is arranged around core, domain, feature, state, and test concerns. The FastAPI backend lives in `Backend/`; see [Backend/README.md](Backend/README.md) for backend operations and setup. The `web/` host is the standard Flutter Web scaffold; its icons are generated Flutter placeholders rather than custom Chikitshaa artwork.

## Requirements and setup

Install Flutter (including the Dart SDK), Git, and the platform tools for the target you want to run. For Chrome, install Google Chrome. For Android, install Android Studio with the Android SDK and an emulator or connect a device.

From PowerShell, change to the project directory and run:

```powershell
cd "S:\Swasthyasetu\swasthyasetu"
flutter doctor -v
flutter pub get
```

For detailed Windows, Chrome, Android, and test instructions, see [docs/SETUP.md](docs/SETUP.md). Web and Android host projects are included.

### Run on Chrome

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8001/api/v1
```

### Run on an Android emulator

Start an emulator and pass the Android emulator's host-loopback address:

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1
```

For a physical device, use a reachable backend host or, preferably, a trusted HTTPS URL. Local HTTP is only for a trusted private development network and debug builds:

```powershell
flutter run -d <device-id> --dart-define=API_BASE_URL=http://<REACHABLE_HOST>:8001/api/v1
```

Release builds require an HTTPS API URL. For production Android:

```powershell
flutter build appbundle --release --dart-define=API_BASE_URL=https://YOUR_PRODUCTION_DOMAIN/api/v1
```

### Start and check the backend

From `Backend`, start the existing Compose project. Do not omit the project name, which keeps this app separate from other Compose projects:

```powershell
cd Backend
docker compose -p swasthyasetu-new -f compose.yaml up -d --build
docker compose -p swasthyasetu-new -f compose.yaml ps
Invoke-WebRequest http://127.0.0.1:8001/health
Invoke-WebRequest http://127.0.0.1:8001/ready
```

The API is published on host port `8001` and listens on container port `8000`. `/health` checks liveness; `/ready` also checks PostgreSQL and Redis. The database is published on host port `5433` and listens on container port `5432`. Do not run database migrations as part of routine startup.

### Format, analyze, and test

```powershell
dart format .
flutter analyze
flutter test
```

## Current implementation status

The repository contains a Flutter frontend and a FastAPI backend. Some frontend workflows remain illustrative or incomplete; see [INTEGRATION.md](INTEGRATION.md) and [docs/FRONTEND_BACKEND_COMPATIBILITY.md](docs/FRONTEND_BACKEND_COMPATIBILITY.md) for integration scope and known gaps. Neither component is validated for production clinical use.

| Area | Status |
|---|---|
| Authentication and role workspaces | API-backed login and backend-derived roles; see integration limits |
| Patient, referral, and follow-up workflows | Partially implemented; in-memory only |
| Referral attendance and consultation lifecycle | Partially implemented; selected state transitions have unit tests |
| Supervisor metrics and worker summaries | Partially implemented; sample/illustrative data |
| AI Health Agent | Backend-backed chat with consent and role checks; not a substitute for clinical care |
| Backend and authenticated API workflows | FastAPI implementation in `Backend/`; refer to integration documentation for supported workflows and gaps |
| Android host configuration | Included; debug-only cleartext exception for local development |
| Web host configuration | Partially implemented; standard host scaffold included, Chrome runtime verification is environment-dependent |
| Test coverage | Includes API configuration, login response/error handling, and referral state tests |

The status table in [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) provides more detail and separates implemented behavior from remaining work.

## Privacy and demo-data disclaimer

- The records in `lib/state/app_state.dart` are sample records intended for demonstration. Do not treat them as real patient records.
- New demo entries exist only in application memory and are not saved to a server or local database.
- Authentication and role authorization are provided by the configured backend; this application has not been validated for production clinical use. Do not use real patient information until deployment, security, privacy, and clinical validation are complete.
- Document upload and password recovery are not implemented. The AI Health Agent is not a substitute for professional medical judgment; see [INTEGRATION.md](INTEGRATION.md) for its access and runtime requirements.
- Do not add real patient information, personal medical details, passwords, API keys, or credentials to the repository, issues, screenshots, tests, or sample data.
- This demonstration does not replace clinical systems or professional medical judgment.

## Contributing

1. Discuss larger behavior or architecture changes in an issue before implementation.
2. Keep changes focused and preserve the distinction between patient-reported and facility-confirmed attendance.
3. Use synthetic data only. Never include personal health information or secrets.
4. Before proposing a change, run `dart format .`, `flutter analyze`, and `flutter test` when your Flutter environment supports them. Describe any checks you could not run.
5. Update the relevant documentation when behavior or setup changes.

No separate Code of Conduct or contribution license is provided in this checkout.

## License

No `LICENSE` file is present and no license is declared in `pubspec.yaml`. The project should be treated as having no granted open-source license until its owner chooses and adds one. Do not assume that it is licensed for reuse or redistribution.


## FastAPI integration

See [INTEGRATION.md](INTEGRATION.md) for API URL configuration, role-based workflows, known endpoint gaps, and validation steps. The API base URL is supplied using `--dart-define=API_BASE_URL=...`.
