# Architecture

## Overview

Chikitshaa is a Flutter application organized by app foundation, domain models, feature screens, and application state. The existing structure is suitable for the current scope, so this documentation update does not move or rename source files.

```mermaid
flowchart TD
    Entry[lib/main.dart] --> App[lib/app.dart]
    App --> Scope[ProviderScope]
    Scope --> Routes[MaterialApp named routes]
    WebHost[web/ Flutter host] --> App
    Routes --> Auth[features/auth/auth_screens.dart]
    Routes --> Home[features/home/home_screen.dart]
    Home --> RoleViews[Role-specific overview and workspaces]
    RoleViews --> Assistant[features/assistant/assistant_coming_soon_screen.dart]
    RoleViews --> SharedUI[core/widgets.dart]
    Auth --> Controller[appControllerProvider]
    RoleViews --> Controller
    Controller --> State[AppState and AppController]
    State --> Models[domain/models.dart]
    State --> SampleData[In-memory sample data]
    Theme[core/app_theme.dart] --> App
    Tests[test/state/app_state_test.dart] --> Controller
```

The chart describes the current code, not a deployed topology. The repository includes a standard Flutter Web host and no Android host. There is no API, database, repository/data-source layer, network client, or external service integration.

## Application entry and navigation

- `lib/main.dart` initializes Flutter bindings and calls `runApp(const SwasthyaSetuApp())`.
- `lib/app.dart` wraps the app in `ProviderScope`, configures the Material 3 theme, and declares named routes for welcome (`/`), login, registration, password help, and home.
- `lib/features/auth/auth_screens.dart` implements the welcome and demo entry flows. Signing in sets an in-memory user and replaces the route stack with `/home`.
- `lib/features/home/home_screen.dart` chooses the five navigation destinations and child pages for the current `UserRole`. It redirects to login if no in-memory user is set and signs out back to `/`.
- Navigation inside a signed-in workspace uses `NavigationBar` and a selected index; it is not a separate URL/deep-link router.

`UserRole` contains `admin`, `asha`, `doctor`, and `patient`, matching the FastAPI `UserRole` enum. The legacy supervisor concept is mapped to the backend administrator workspace; no fifth role is exposed.

## State management and data flow

`lib/state/app_state.dart` defines `appControllerProvider` as a `StateNotifierProvider<AppController, AppState>`. `AppState` holds the optional current user and lists of patients, referrals, follow-ups, and activity entries. The initial controller state references local sample collections in this same file.

Screens watch the provider with Riverpod to render current state and call controller methods to update it. Controller operations create updated state/list values, then Riverpod notifies subscribed screens. The state is local to the running app:

1. A screen reads or watches `appControllerProvider`.
2. User actions call methods on `AppController` (for example `addReferral`, `reportAttendance`, `saveConsultation`, or `completeFollowUp`).
3. The controller replaces the affected in-memory lists and publishes a new `AppState`.
4. Dependent screens render the new state.

No persistence, migrations, synchronization, caching, network error handling, or service abstraction exists. Restarting the process resets the state to sample data.

## Domain models

`lib/domain/models.dart` contains the data types used across state and screens:

- `AppUser` and `UserRole`
- `Patient`
- `Referral`, `ReferralStatus`, and `AttendanceStatus`
- `FollowUp` and `FollowUpStatus`
- `ActivityEntry`

Referral status and attendance source are separate fields. For example, `AttendanceStatus.patientReported` does not itself advance the referral status to facility-confirmed. The controller requires facility confirmation before marking a consultation as occurred; saved consultation documentation marks the referral completed.

## Feature modules

### Authentication

`lib/features/auth/auth_screens.dart` contains welcome, demo login, patient registration, and password-help UI. It performs local field validation and sets demo state; it does not authenticate a credential or persist an account.

### Home and role workspaces

`lib/features/home/home_screen.dart` maps role and navigation index to overview screens and workspace widgets. `lib/features/home/workspaces.dart` contains patient search/registration/details, referrals, consultation dialog/history, follow-ups, patient records, worker monitoring, activity, and profile views. Multiple role-specific functions currently share these two files rather than separate per-role directories.

### Health Assistant

`lib/features/assistant/assistant_coming_soon_screen.dart` renders a static placeholder. It does not call an AI model or provide health advice.

## Recommended organization if the app grows

The current layout is adequate for this small demo, so moving files now would add churn without changing behavior. If role workflows or remote data services grow, split them incrementally along these boundaries:

```text
lib/
|-- core/                 # Theme and reusable presentation widgets
|-- domain/
|   `-- models.dart       # Shared domain entities and status types
|-- state/                # Application state and controllers
|-- services/             # Future API clients and service interfaces
`-- features/
    |-- auth/
    |-- asha_worker/
    |-- patient/
    |-- doctor/
    |-- supervisor/       # Current oversight role; not a separate admin system
    |-- referrals/
    `-- health_assistant/
```

Keep the current Supervisor role name unless product requirements establish a separate Administrator role. Add services only when real data sources are introduced, and move a workflow only when its code can be separated without changing navigation or state behavior.

## Shared UI and theme

- `lib/core/app_theme.dart` defines the color palette and Material theme.
- `lib/core/widgets.dart` provides shared display widgets such as `SectionHeading`, `MetricCard`, `StatusBadge`, `EmptyState`, `InfoRow`, and date formatting.

## Tests

`test/state/app_state_test.dart` creates an `AppController` directly and checks four referral lifecycle cases: patient-reported attendance, facility attendance, pending doctor documentation after a consultation is reported, and saving clinician-entered consultation details. `test/widget_test.dart` is a small welcome-screen smoke test. There are no broader widget, integration, backend, or platform tests in the inspected tree.

## Extension points

If the demo is extended beyond local use, introduce data/service abstractions and persistence deliberately, then add real authentication and server-side authorization before handling health data. Keep UI state, domain rules, and remote I/O separate. Add tests for the new service and failure paths. These are future architecture recommendations, not current features.
