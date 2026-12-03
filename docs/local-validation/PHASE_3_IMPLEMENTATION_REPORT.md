# SwasthyaSetu Phase 3 Implementation Report

> Historical snapshot: port `8000` examples in this report predate the current
> Windows/Compose API configuration, which uses host port `8001`. See
> [INTEGRATION.md](../../INTEGRATION.md) for current launch commands.

## Summary

Phase 3 adds follow-up coordination, consent-scoped two-way messaging, independent patient and facility attendance records, patient report retrieval UI, and idempotent workflow notifications. Existing roles and authorization boundaries were retained.

The approved additive migration was applied to the configured local database after confirming its revision was `8b5e2f1c4a70`. The database now reports `a31c9e72b614 (head)`. No deployment, commit, or push was performed.

## Features already present

The Phase 2 validation reports (`docs/PHASE_2_LOCAL_VALIDATION_REPORT.md` and `runtime-validation-report.md`) and source code showed that the platform already had:

- ASHA patient registration and appointment scheduling.
- Doctor appointment confirmation/status updates, rescheduling, consultation and prescription workflows.
- Doctor-created follow-ups and patient in-app notifications.
- ASHA-to-patient messages, private authenticated report storage/retrieval, and notification preferences.
- Appointment status history, notification records, and a Celery appointment-reminder task.

Phase 3 extended these workflows rather than introducing replacement roles or duplicate systems.

## Features implemented

### Follow-ups

- Doctors can create follow-ups with a due date, reason, instructions, and optional appointment, consultation, and prescription links.
- Doctors can filter follow-ups by pending, completed, overdue, or cancelled state and complete/cancel open follow-ups.
- Assigned ASHA workers can view follow-ups and update a separate coordination status/note. They cannot change doctor-authored instructions.
- Patients can view upcoming follow-ups.
- A scheduled Celery task creates approaching (within 24 hours) and overdue in-app notifications. Notification records are deduplicated.
- The Flutter consultation/prescription flow offers to create a linked follow-up; doctors can also schedule one from an appointment or patient view.

### Patient messaging

- Patients can view ASHA messages and reply. ASHA workers can view assigned-patient threads and replies.
- Messages include timestamps and read state; both sides can mark received messages as read.
- Flutter shows unread indicators and notification lists with read actions.
- Messaging requires active explicit patient-registration consent and a current patient assignment. Message content is not exposed through doctor or admin endpoints.

### Appointment attendance

- Patient self-reports are stored as distinct status-history events and do not change the appointment’s facility status.
- Doctors confirm actual attendance as attended or missed. These changes are separately audited.
- ASHA workers can see both patient-reported and facility-confirmed attendance.
- A patient-reported or facility-confirmed missed appointment generates an in-app notification for the assigned ASHA worker; facility-confirmed misses also notify the patient.
- Appointment scheduling, rescheduling, and state changes retain status history. Rescheduling notifications are keyed to each history event.

### Patient reports

- The Patient dashboard now lists report name, upload date, and report type and retrieves report bytes through the authenticated API before invoking the platform save-file dialog.
- Private storage and API ownership checks remain in place. Metadata responses omit the storage key; unavailable files produce an explicit API error shown to the patient.
- Report-upload notifications are created for the patient.

### Workflow notifications

In-app notifications cover new messages, patient replies, scheduled/rescheduled/missed appointments, follow-up creation/approaching/overdue, and report uploads. Notification preference checks, read state, and a database uniqueness constraint support idempotent creation.

## Backend API changes

Implemented or extended routes in `Backend/app/api/v1/endpoints/clinical.py`:

- Follow-ups: `POST /doctors/patients/{patient_id}/follow-ups`, `GET /doctors/follow-ups`, `GET /asha/follow-ups`, `PATCH /asha/follow-ups/{follow_up_id}/coordination`, `PATCH /doctors/follow-ups/{follow_up_id}/status`, and `GET /patients/me/follow-ups`.
- Messaging: ASHA send/thread/list/read routes and patient list/reply/read routes under `/asha/...` and `/patients/me/messages`.
- Attendance: `POST /patients/me/appointments/{appointment_id}/attendance` for self-report and `PATCH /doctors/appointments/{appointment_id}/attendance` for facility confirmation.
- Reports: authenticated list/download responses now provide safe metadata and explicit missing-file errors; existing private-storage authorization remains.
- Existing appointment scheduling/status/rescheduling routes create workflow notifications.
- In-app notification list/read endpoints are exposed to patients and ASHA workers.

`Backend/app/worker/tasks.py` and `Backend/app/worker/celery_app.py` add scheduled follow-up notification processing.

## Database changes

Migration `a31c9e72b614` (`Backend/migrations/versions/a31c9e72b614_complete_phase3_workflows.py`) adds:

- Follow-up consultation/prescription links, reason/instructions, and ASHA coordination status/note. Existing rows receive a legacy reason/instructions backfill.
- Optional notification `source_id` and a unique constraint on user, notification type, and source.

The migration was applied only to the local database, after confirming the prior revision. No database or Docker volume was deleted or recreated.

## Flutter changes

`swasthyasetu-main/lib/features/home/home_screen.dart` connects role-specific dashboard tabs/actions to the backend:

- Doctor/ASHA/patient follow-up lists, doctor follow-up creation and status actions, and ASHA coordination updates.
- ASHA messaging and patient replies with timestamps, unread/read state, and notification indicators.
- Patient attendance self-report and doctor facility attendance confirmation, plus appointment rescheduling.
- Patient report listing and authenticated download/save with loading, empty, success, and error feedback.

The existing Admin, ASHA, Doctor, and Patient role tabs and backend authorization remain in place.

## Authorization decisions

- Doctors must be active and verified and have a current patient access grant.
- ASHA actions are limited to currently assigned patients. Messaging additionally requires explicit granted registration consent.
- Patient actions are scoped to the authenticated patient’s own records.
- Admins do not receive clinical report or messaging access.
- ASHA coordination fields are separate from doctor-authored clinical status/instructions.
- Patient attendance reports are never treated as facility confirmation.

## Tests and actual results

- Backend syntax: `python3 -m compileall -q app tests migrations` — passed.
- Focused Phase 3 tests: `python -m pytest -q tests/test_phase3_workflows.py` in an isolated temporary environment — **6 passed**.
- Full backend suite: `python -m pytest -q` in the same environment — **33 passed**. Pytest reported one Starlette/httpx deprecation warning from the test-client dependency.
- Flutter formatting: Dart format tool formatted `lib/features/home/home_screen.dart`.
- `flutter analyze` — **No issues found**.
- `flutter test` — **All tests passed (10 tests)**.
- API-level synthetic care journey test — passed, covering admin staff creation, consented patient registration, appointment scheduling/confirmation, consultation/prescription, linked follow-up, messaging/reply, attendance report/confirmation, and patient prescription/report/follow-up retrieval.
- Migration verification: `alembic current` — **`a31c9e72b614 (head)`**.

No browser-driven end-to-end session was run in this implementation pass. External SMS/email delivery was not exercised; tests cover in-app notification creation, preferences, read state, and deduplication.

## Remaining limitations

- Actual attendance confirmation is currently doctor-only. The existing four-role model has no separate facility-staff role, so none was added.
- Follow-up approaching/overdue notification generation depends on the configured Redis broker and Celery worker/beat being running. The task logic and in-app notification state were tested, but a live background delivery service was not started.
- External email/SMS delivery remains dependent on the existing provider configuration and was not validated.
- A real browser/manual UI run remains to be performed using the instructions below.

## Manual browser testing instructions

1. Run the existing local backend and ensure its database is at `a31c9e72b614`. Do not run deployment steps.
2. Open the local API documentation at `http://127.0.0.1:8000/docs` if API-level inspection is needed.
3. Start the Flutter app locally for Chrome with the local API URL, for example:

   ```sh
   cd swasthyasetu-main
   flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
   ```

4. Sign in as an Admin; create an ASHA worker and Doctor, activate their accounts, verify the Doctor, and grant the Doctor access to the synthetic patient.
5. Sign in as the ASHA worker; register a synthetic patient with consent, schedule an appointment, send a message, and upload a synthetic PDF report.
6. Sign in as the Doctor; confirm the appointment, add a consultation and prescription, choose **Schedule** when prompted to create a linked follow-up, and verify pending/overdue/completed views as appropriate.
7. Sign in as the ASHA worker; verify the assigned patient’s follow-up and appointment attendance, reply thread, unread indicators, and notifications. Update coordination status without changing clinical instructions.
8. Sign in as the patient; reply to the ASHA worker and report attendance. Verify the self-report does not change facility attendance; then confirm actual attendance separately as the Doctor. Open Reports and save the synthetic PDF; verify prescription and upcoming follow-up views.
9. Repeat access attempts with an unrelated ASHA worker, another patient, a Doctor without a grant, and an Admin to verify that private records/messages are not exposed.

Use synthetic patient details only. Do not use production patient data.
