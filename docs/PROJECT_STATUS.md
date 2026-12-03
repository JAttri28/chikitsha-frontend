# Project status — frontend/backend integration pass

This status reflects the supplied Flutter source and FastAPI backend archive. The frontend has been changed to use backend authentication and the API routes listed in `INTEGRATION.md`. It has not yet been run through Flutter analysis or tested against a live backend in this environment.

| Area | Current state |
|---|---|
| Authentication | API login, refresh, logout, activation and password reset flows wired |
| Role resolution | Role comes from `/users/me`; frontend role picker/demo shortcuts removed |
| ASHA | Profile, patient list/registration, appointments, vitals, reports upload and patient messages wired |
| Doctor | Authorized patients, appointments, status changes, consultation, prescription and follow-up creation wired |
| Patient | Dashboard, appointments, prescriptions, treatment history, reports and messages wired |
| Admin | Backend statistics; searchable role-filtered safe profiles; ASHA/Doctor creation and permitted profile updates; account status; Doctor verification; actor-aware audit history; consent-checked Doctor access grant listing/grant/revocation |
| Persistence | Backend API is the source of truth; no local demo state used by active workspace |
| Platform | Existing Flutter Web host retained; Android host is not included in the supplied project |
| Validation | Flutter SDK unavailable in the editing environment; local dependency resolution, formatting, analysis and tests remain required |

See `../INTEGRATION.md` for known backend gaps and runtime configuration.
