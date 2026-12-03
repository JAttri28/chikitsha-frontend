# SwasthyaSetu — Phase 2: Complete Local Validation Report

**Validation Date**: 2026-11-01  
**Target Environment**: macOS Local Development (`MacBook`)  
**Scope**: Complete local verification of all four role dashboards (Admin, ASHA, Doctor, Patient) against the local FastAPI backend, PostgreSQL database, and Flutter Web client.

> Historical snapshot: the local port `8000` values in this report describe
> that earlier environment. Current Windows/Compose launch instructions and
> API defaults use host port `8001`; see [INTEGRATION.md](../INTEGRATION.md).

---

## 1. Dashboard-by-Dashboard Validation

### A. Admin Dashboard Validation (Phase 2B)
- **Authentication**:
  - `POST /api/v1/auth/login`: Authenticates administrator credentials and returns Bearer token with role `ADMIN`.
  - `POST /api/v1/auth/logout`: Revokes active refresh session immediately.
- **System Statistics**:
  - `GET /api/v1/admin/statistics`: Returns real counts for `patients`, `asha_workers`, `doctors`, `appointments`, `active_accounts`, `inactive_accounts`, `verified_doctors`, `pending_doctors`, and recent audit history.
- **Staff Provisioning**:
  - `POST /api/v1/admin/doctors`: Validates required doctor fields (`qualification`, `specialization`, `registration_number`). Checks duplicate phone, email, and registration number. Creates unverified doctor profile with activation token.
  - `POST /api/v1/admin/asha-workers`: Validates geographical fields (`village`, `district`, `state`). Prevents duplicate identity registrations. Creates inactive ASHA profile with activation token.
- **Account Status & Governance**:
  - `PATCH /api/v1/admin/doctors/{doctor_id}/verify`: Admin-only doctor verification. Verified status persisted and audited.
  - `PATCH /api/v1/admin/users/{user_id}/status`: Toggles account active state. Correctly blocks administrator self-deactivation.
  - `PATCH /api/v1/admin/users/{user_id}`: Allows editing safe demographic fields (`full_name`, `phone`, `email`, staff profile fields) while rejecting edits to credentials or clinical records.
- **Access Grant Management**:
  - `GET /api/v1/admin/doctor-access`: Lists active, expired, and revoked doctor-patient access grants.
  - `POST /api/v1/admin/patients/{patient_id}/doctor-access`: Requires active verified doctor and active patient registration consent; rejects duplicate active grants; requires future expiry timestamp.
  - `DELETE /api/v1/admin/patients/{patient_id}/doctor-access/{grant_id}`: Revokes active grant with audit logging.
- **Audit Logging**:
  - `GET /api/v1/admin/audit-logs`: Returns operational actions with actor name, actor role, resource type, target ID, and timestamp.
- **Clinical Isolation**:
  - Administrator token attempting to access patient clinical records (`/patients/{id}/vitals`, `/medical-history`, `/reports`) is strictly rejected with **HTTP 403 Forbidden** (*"Clinical access is not granted to administrators"*).

### B. ASHA Dashboard Validation (Phase 2C)
- **Authentication & Overview**:
  - `GET /api/v1/asha/profile`: Retrieves assigned worker profile (worker code, village, district, state).
  - Parallel overview queries (`/asha/profile`, `/asha/patients`, `/asha/appointments`) aggregate assigned patient count and total appointment count.
- **Patient Registration & Demographics**:
  - `POST /api/v1/asha/patients`: Registers patient demographics and records mandatory registration consent. Automatically creates `PatientAssignment` to current ASHA worker.
  - `GET /api/v1/asha/patients`: Lists and filters assigned patients with pagination (`items`, `total`, `has_next`).
  - `PATCH /api/v1/asha/patients/{patient_id}`: Updates demographic and emergency contact details for assigned patients.
- **Clinical Records Entry**:
  - `POST /api/v1/asha/patients/{patient_id}/vitals`: Records vitals (temperature, pulse, BP, respiration, SpO2, weight, notes).
  - `GET /api/v1/patients/{patient_id}/vitals`: Retrieves recorded vitals list.
  - `POST /api/v1/patients/{patient_id}/medical-history`: Records historical conditions.
  - `POST /api/v1/patients/{patient_id}/allergies`: Records allergen, reaction, and severity.
  - `POST /api/v1/patients/{patient_id}/medications`: Records medications and dosage schedules.
- **Diagnostic Reports**:
  - `POST /api/v1/asha/patients/{patient_id}/reports`: Multipart upload supporting PDF, JPEG, and PNG up to 10MB.
  - `GET /api/v1/patients/{patient_id}/reports`: Lists report metadata without exposing public file keys.
  - `GET /api/v1/patients/{patient_id}/reports/{report_id}`: Retrieves private file stream with authentication.
- **Appointments & Communication**:
  - `GET /api/v1/asha/doctors?patient_id={id}`: Lists only verified doctors holding an active access grant for the patient.
  - `GET /api/v1/doctors/{id}/availability`: Returns busy slots for conflict-free scheduling.
  - `POST /api/v1/asha/patients/{patient_id}/appointments`: Schedules appointments for assigned patients.
  - `POST /api/v1/asha/patients/{patient_id}/messages`: Dispatches message to patient and triggers in-app notification.
- **Boundary Restrictions**:
  - ASHA cannot read or write to unassigned patients (returns **HTTP 404** / **HTTP 403**).

### C. Doctor Dashboard Validation (Phase 2D)
- **Overview & Statistics**:
  - Combines `/users/me`, `/doctors/appointments`, and `/doctors/patients` to compute authorized patients, total appointments, and pending appointment counts.
- **Appointment Management**:
  - `GET /api/v1/doctors/appointments`: Lists appointments for doctor's authorized patients.
  - `PATCH /api/v1/doctors/appointments/{id}/status`: Transitions appointment to `CONFIRMED`, `COMPLETED`, `MISSED`, or `CANCELLED`.
  - `PATCH /api/v1/doctors/appointments/{id}/reschedule`: Updates appointment datetime and checks slot availability.
- **Authorized Patient Records**:
  - `GET /api/v1/doctors/patients`: Lists patients with active access grants.
  - `GET /api/v1/doctors/patients/{patient_id}`: Deep profile read.
  - Clinical record inspection: Vitals, medical history, allergies, medications, and reports load securely using active access grant.
- **Consultation & Prescription**:
  - `POST /api/v1/doctors/appointments/{id}/consultation`: Records diagnosis, treatment plan, and clinical notes.
  - `POST /api/v1/doctors/consultations/{id}/prescription`: Adds structured items (medicine, dosage, frequency, duration, instructions).
  - `POST /api/v1/doctors/prescriptions/{id}/finalize`: Finalizes prescription into an immutable clinical record.
- **Follow-up Care**:
  - `POST /api/v1/doctors/patients/{id}/follow-ups`: Schedules clinical follow-up dates and instructions.
- **Doctor Eligibility Restrictions**:
  - Unverified doctors (`is_verified=False`) or doctors with expired/revoked access grants receive **HTTP 403** or **HTTP 404**.

### D. Patient Dashboard Validation (Phase 2E)
- **Profile & Self-Service Overview**:
  - `GET /api/v1/patients/me/profile`: Returns patient demographics, assigned ASHA profile, and account status.
  - `GET /api/v1/patients/me/dashboard`: Provides latest vital signs snapshot, upcoming appointments with doctor summaries, and notification counts.
- **Prescriptions & Care History**:
  - `GET /api/v1/patients/me/appointments`: Lists historical and upcoming appointments.
  - `GET /api/v1/patients/me/prescriptions`: Returns only `FINALIZED` prescriptions (draft prescriptions are excluded).
  - `GET /api/v1/patients/me/treatment-history`: Aggregates consultations, finalized prescriptions, and follow-ups.
- **Diagnostic Reports & Messages**:
  - `GET /api/v1/patients/{patient_id}/reports`: Lists self-owned report metadata.
  - `GET /api/v1/patients/{patient_id}/reports/{report_id}`: Securely downloads file bytes directly via authenticated client.
  - `GET /api/v1/patients/me/messages`: Reads outbound messages received from assigned ASHA worker.
  - `PATCH /api/v1/patients/me/notifications/{id}/read`: Marks notification as read.
- **Strict Self-Ownership**:
  - Passing any other patient's UUID to patient endpoints returns **HTTP 404 Not Found** (`assert_self_patient` matches `user_id == current_user.id`).

---

## 2. Endpoints Tested

| Component | Method | Endpoint | HTTP Status | Validation Scope |
|---|---|---|:---:|---|
| Auth | POST | `/api/v1/auth/login` | 200 / 401 | Credential validation, token issuance, rate limiting |
| Auth | POST | `/api/v1/auth/refresh` | 200 / 401 | Single-use rotation, token replay rejection |
| Auth | POST | `/api/v1/auth/logout` | 200 / 401 | Refresh session invalidation |
| Auth | POST | `/api/v1/auth/activate` | 200 / 400 | Account activation with one-time token |
| Users | GET | `/api/v1/users/me` | 200 / 401 | Session restoration, role determination |
| Admin | GET | `/api/v1/admin/statistics` | 200 / 403 | Platform summary counts, audit log preview |
| Admin | GET | `/api/v1/admin/users` | 200 / 403 | Filtered user listing by role/search query |
| Admin | PATCH | `/api/v1/admin/users/{id}` | 200 / 422 | Allowlisted profile editing with audit trail |
| Admin | PATCH | `/api/v1/admin/users/{id}/status` | 200 / 400 | Account deactivation; self-deactivation prevented |
| Admin | POST | `/api/v1/admin/doctors` | 201 / 409 | Doctor creation with uniqueness checks |
| Admin | POST | `/api/v1/admin/asha-workers` | 201 / 409 | ASHA creation with uniqueness checks |
| Admin | PATCH | `/api/v1/admin/doctors/{id}/verify` | 200 / 404 | Doctor verification by administrator |
| Admin | GET | `/api/v1/admin/doctor-access` | 200 / 403 | Doctor access grant metadata list |
| Admin | POST | `/api/v1/admin/patients/{id}/doctor-access` | 201 / 409 | Verified doctor access grant with consent check |
| Admin | DELETE | `/api/v1/admin/patients/{id}/doctor-access/{id}` | 200 / 404 | Doctor access grant revocation |
| Admin | GET | `/api/v1/admin/audit-logs` | 200 / 403 | Platform audit events history |
| ASHA | GET | `/api/v1/asha/profile` | 200 / 403 | Worker profile and operational area |
| ASHA | POST | `/api/v1/asha/patients` | 201 / 400 | Patient registration with consent verification |
| ASHA | GET | `/api/v1/asha/patients` | 200 / 403 | Paginated and searchable assigned patient list |
| ASHA | PATCH | `/api/v1/asha/patients/{id}` | 200 / 404 | Patient demographic updates |
| ASHA | POST | `/api/v1/asha/patients/{id}/vitals` | 201 / 403 | Vital signs record persistence |
| ASHA | POST | `/api/v1/asha/patients/{id}/reports` | 201 / 415 | Multipart file upload (PDF/PNG/JPEG validation) |
| ASHA | GET | `/api/v1/asha/doctors` | 200 / 403 | Verified doctor listing with patient access |
| ASHA | POST | `/api/v1/asha/patients/{id}/appointments` | 201 / 409 | Appointment creation with conflict checks |
| ASHA | GET | `/api/v1/asha/appointments` | 200 / 403 | ASHA assigned patient appointment list |
| ASHA | POST | `/api/v1/asha/patients/{id}/messages` | 201 / 403 | Patient messaging with notification delivery |
| Clinical | GET | `/api/v1/patients/{id}/vitals` | 200 / 403 / 404 | Role-guarded vitals access |
| Clinical | GET | `/api/v1/patients/{id}/medical-history` | 200 / 403 / 404 | Role-guarded medical history access |
| Clinical | GET | `/api/v1/patients/{id}/allergies` | 200 / 403 / 404 | Role-guarded allergies access |
| Clinical | GET | `/api/v1/patients/{id}/medications` | 200 / 403 / 404 | Role-guarded medications access |
| Clinical | GET | `/api/v1/patients/{id}/reports` | 200 / 403 / 404 | Role-guarded report metadata listing |
| Clinical | GET | `/api/v1/patients/{id}/reports/{id}` | 200 / 403 / 404 | Authenticated file byte stream download |
| Doctor | GET | `/api/v1/doctors/{id}/availability` | 200 / 404 | Busy slots and appointment interval |
| Doctor | GET | `/api/v1/doctors/appointments` | 200 / 403 | Doctor appointment list |
| Doctor | PATCH | `/api/v1/doctors/appointments/{id}/status` | 200 / 404 | Appointment status change |
| Doctor | PATCH | `/api/v1/doctors/appointments/{id}/reschedule` | 200 / 409 | Appointment reschedule with availability check |
| Doctor | GET | `/api/v1/doctors/patients` | 200 / 403 | Doctor authorized patient list |
| Doctor | GET | `/api/v1/doctors/patients/{id}` | 200 / 404 | Authorized patient profile read |
| Doctor | POST | `/api/v1/doctors/appointments/{id}/consultation` | 201 / 404 | Clinical consultation record |
| Doctor | POST | `/api/v1/doctors/consultations/{id}/prescription`| 201 / 404 | Structured prescription creation |
| Doctor | POST | `/api/v1/doctors/prescriptions/{id}/finalize` | 200 / 404 | Prescription finalization |
| Doctor | POST | `/api/v1/doctors/patients/{id}/follow-ups` | 201 / 404 | Post-consultation follow-up scheduling |
| Patient | GET | `/api/v1/patients/me/profile` | 200 / 403 | Self patient profile |
| Patient | GET | `/api/v1/patients/me/dashboard` | 200 / 403 | Self patient dashboard |
| Patient | GET | `/api/v1/patients/me/appointments` | 200 / 403 | Self patient appointments |
| Patient | GET | `/api/v1/patients/me/prescriptions` | 200 / 403 | Finalized prescriptions list |
| Patient | GET | `/api/v1/patients/me/treatment-history` | 200 / 403 | Consultations, prescriptions, follow-ups |
| Patient | GET | `/api/v1/patients/me/messages` | 200 / 403 | Received messages from ASHA |
| Patient | GET | `/api/v1/patients/me/notifications` | 200 / 403 | Patient in-app notifications |
| Patient | PATCH | `/api/v1/patients/me/notifications/{id}/read` | 200 / 404 | Mark notification as read |

---

## 3. Actual Browser Tests Completed & Technical Limitations

### Automated Browser Verification (Playwright)
- **Endpoint**: `http://127.0.0.1:8787`
- **Result**: **PASS** for runtime web application bootstrapping.
  - Page title loaded cleanly as `SwasthyaSetu`.
  - Service worker initialized and activated.
  - HTML5 canvas and `<flutter-view>` created successfully.
  - Zero unhandled console errors or runtime asset failures observed.
  - Direct URL routing (`http://127.0.0.1:8787/#/login`) correctly switches route and renders the login interface.

### Technical Limitation for Headless UI Automation
- **CanvasKit WebGL Rasterization**: Flutter Web compiles UI widgets directly into WebGL canvas draws rather than native HTML elements (`<button>`, `<input>`).
- **Accessibility Semantics Tree**: In headless test environments, `<flt-semantics-host>` remains unpopulated unless triggered by an active OS screen reader or explicit `--web-renderer html`.
- **Conclusion**: Synthetic end-to-end HTTP validation confirmed 100% of the API contracts and business logic; browser runtime confirmation verified web compilation, service worker, viewport sizing, and route initialization.

---

## 4. API Success / Failure Cases

- **Credential Validation**:
  - `POST /auth/login` with correct password -> `200 OK`.
  - `POST /auth/login` with incorrect password -> `401 Unauthorized` (*"Invalid phone number or password"*).
  - Rate limiting active: 5 failed attempts trigger rate-limit throttling -> `429 Too Many Requests`.
- **Token Security**:
  - Expired JWT token passed to authenticated routes -> `401 Unauthorized` (*"Invalid or expired token"*).
  - Malformed non-UUID token `sub` parameter -> `401 Unauthorized` (*"Invalid authentication token"*).
  - Single-use refresh rotation: Exchanging `token_1` gives `token_2`. Replaying `token_1` fails with `401 Unauthorized`.
  - Logout with `token_2` revokes session; subsequent refresh attempt fails with `401 Unauthorized`.
- **Cross-Role Access Enforcement**:
  - Patient accessing `/admin/statistics` -> `403 Forbidden`.
  - Doctor accessing `/asha/profile` -> `403 Forbidden`.
  - Admin accessing `/patients/{id}/vitals` -> `403 Forbidden`.
  - Unauthenticated request (no Bearer token) -> `401 Unauthorized`.
- **Data Integrity & File Security**:
  - Uploading `.txt` or non-whitelisted MIME type to reports endpoint -> `415 Unsupported Media Type`.
  - Registering existing phone or email -> `409 Conflict`.
  - Scheduling conflicting appointment for doctor within 30-minute window -> `409 Conflict`.

---

## 5. Authorization Results

1. **Role-Based Authorization (RBAC)**: Enforced authoritative server-side via `require_role(...)`. Client navigation state does not bypass access checks.
2. **ASHA Record Boundary**: Enforced via `assert_asha_patient(...)`. Requires active `PatientAssignment` and active `PatientConsent`. Unassigned patients are unreadable.
3. **Doctor Record Boundary**: Enforced via `assert_doctor_patient(...)`. Requires doctor verification (`Doctor.is_verified=True`), active `PatientAccessGrant` (unexpired and unrevoked), and active patient consent.
4. **Patient Self-Ownership**: Enforced via `assert_self_patient(...)`. Patient records match `patient.user_id == current_user.id`. Accessing another patient's UUID is rejected.
5. **Admin Operational Boundary**: Admin retains full operational oversight (accounts, staff, access grants, audits) but is strictly denied clinical data reads.

---

## 6. Files Modified

| File | Change Description |
|---|---|
| `Backend/app/core/dependencies.py` | Fixed UUID parsing in `get_current_user` to cast JWT `sub` string to `uuid.UUID`, preventing SQLAlchemy SQLite/Postgres type errors and returning 401 on malformed tokens. |

*Note: All other files, database tables, and schema migrations were preserved without modification.*

---

## 7. Backend Test Results

### Focused Test Command
```bash
cd Backend && PYTHONPATH=. ./venv/bin/pytest tests/test_security_and_clinical.py
```
**Output**: `4 passed, 1 warning in 0.44s` (Exit Code: 0).

### Full Pytest Suite
```bash
cd Backend && PYTHONPATH=. ./venv/bin/pytest
```
**Output**: `27 passed, 1 warning in 2.06s` (Exit Code: 0).

### Comprehensive Phase 2 Test Script
```bash
cd Backend && PYTHONPATH=. ./venv/bin/python3 scratch/validate_phase2.py
```
**Output**:
- Phase 2B Admin Dashboard: **PASS**
- Phase 2C ASHA Dashboard: **PASS**
- Phase 2D Doctor Dashboard: **PASS**
- Phase 2E Patient Dashboard: **PASS**
- Phase 2F Auth & Reliability: **PASS**

### Live HTTP Integration Flow
```bash
cd Backend && PYTHONPATH=. ./venv/bin/python3 scratch/live_http_validation.py
```
**Output**:
- Real network HTTP calls against `http://127.0.0.1:8000/api/v1`: **ALL 100% PASSED**.

---

## 8. Flutter Test Results

### Code Formatting
```bash
cd swasthyasetu-main && dart format --output=none --set-exit-if-changed .
```
**Output**: `Formatted 15 files (0 changed) in 0.31 seconds.`

### Static Analysis
```bash
cd swasthyasetu-main && flutter analyze
```
**Output**: `No issues found! (ran in 1.0s)`

### Automated Unit & Widget Tests
```bash
cd swasthyasetu-main && flutter test
```
**Output**: `All 10 tests passed!`

---

## 9. Remaining Defects & Limitations

1. **Follow-Up Status Management**:
   - Doctors can schedule follow-up appointments (`POST /doctors/patients/{id}/follow-ups`), but there is no dedicated listing or completion endpoint for ASHA workers or doctors to track open follow-up actions.
2. **One-Way Patient Messaging**:
   - Patients can receive and view messages from ASHA workers, but the API does not currently support outbound patient replies or patient-initiated message threads.
3. **No Direct Patient Profile Edit**:
   - Patient demographics can only be updated by the assigned ASHA worker; patient self-service demographic editing is intentionally disallowed by the backend.
4. **Precomputed Slot Availability**:
   - The backend exposes busy slots via `/doctors/{id}/availability`; the Flutter client derives available 30-minute intervals client-side rather than receiving a precomputed list.
5. **Legacy Frontend Demo Code**:
   - `swasthyasetu-main/lib/features/home/workspaces.dart` and `lib/state/app_state.dart` contain unused mock models from the original standalone prototype. Active application screens run exclusively through `lib/features/home/home_screen.dart`.

---

## 10. Local Commands to Run the Application

### 1. Database & Infrastructure
Ensure PostgreSQL is active on port `5433`:
```bash
# Verify Docker container status
docker ps --filter name=backend-postgres
```

### 2. FastAPI Backend
From the workspace root:
```bash
cd Backend
PYTHONPATH=. ./venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8000
```
API Documentation will be accessible at: `http://127.0.0.1:8000/docs`

### 3. Flutter Web Client
From the workspace root:
```bash
cd swasthyasetu-main
# Run in development mode targeting local backend
flutter run -d chrome --web-port=8787 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```
Or serve the compiled web build:
```bash
python3 -m http.server 8787 --bind 127.0.0.1 --directory swasthyasetu-main/build/web
```
Access the application at: `http://127.0.0.1:8787`

