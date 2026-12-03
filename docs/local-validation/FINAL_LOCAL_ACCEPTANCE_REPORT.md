# Final Local Acceptance Report

**Test date:** 2026-11-01 (local environment)  
**Scope:** Local SwasthyaSetu API, Flutter Web, and Chrome-visible workflows  
**Overall result:** **FAIL — acceptance remains incomplete.** Core account, patient registration, messaging, vitals, report retrieval, and notification flows were observed. The complete clinical journey is blocked because the Doctor has no patient access grant. Several UI issues also require remediation.

## Preservation and test-data notes

- No application source code was changed. No migration, database reset, volume deletion, deployment, commit, or push was performed.
- The current Alembic revision remained `a31c9e72b614`.
- Synthetic test records were created for the local Admin, ASHA worker, Doctor, and Patient workflows. The synthetic patient was registered with consent.
- Two identical synthetic PDF reports were uploaded during repeated UI attempts; both remain in the local test data. No records or volumes were deleted.
- Email and SMS providers were configured as `none`; no external messages were sent.
- Test credentials and activation tokens are intentionally omitted.
- After verification, the UAT-started Flutter Web, FastAPI, Celery worker, and scheduler processes were stopped. PostgreSQL and Redis were left running; no volumes were touched.

## Local infrastructure

| Check | Result | Observed evidence |
|---|---|---|
| PostgreSQL health | **PASS** | Docker Compose reported `postgres` running and healthy. |
| Alembic revision | **PASS** | `alembic current` returned `a31c9e72b614 (head)`. No migration was run. |
| Redis health | **PASS** | `redis-cli ping` returned `PONG`; Compose reported Redis healthy. |
| FastAPI startup/health | **PASS** | Backend container healthy; `GET /health` returned HTTP 200 with `{"status":"healthy"}`. |
| Flutter Web startup | **PASS** | `GET http://127.0.0.1:5173/` returned HTTP 200, and the app rendered in Chrome. A `HEAD /` probe returned 404; the browser-visible GET route worked. |
| API CORS | **PASS** | OPTIONS preflight from `http://127.0.0.1:5173` returned HTTP 200 and allowed that origin. |
| Celery worker responsiveness | **PASS** | `celery inspect ping` returned `pong`; one worker was online. |
| Celery beat/task execution | **PASS** | Worker logs showed scheduled appointment-reminder and follow-up tasks executing successfully. Follow-up task results were `created: 0`. |
| Follow-up notification scheduling | **NOT TESTED** | No follow-up could be created without the Doctor access grant, so no synthetic due/overdue follow-up notification was scheduled or delivered. |
| Worker/scheduler container health | **FAIL (health check)** | Compose marked both containers unhealthy although the worker answered `inspect ping` and scheduled tasks ran. They inherit the API image's HTTP `/health` probe, which is not appropriate for Celery processes. |

## Browser and workflow results

Evidence links are local screenshots under [`acceptance-evidence/`](./acceptance-evidence/).

| Test | Result | Role / screen | Actual observed result / error | Evidence |
|---|---|---|---|---|
| Admin login and logout | **PASS** | Admin login / dashboard | Synthetic Admin signed in, viewed the Admin workspace, and signed out successfully earlier in the run. The Admin fixture had to be bootstrapped locally because the development-admin setup script was absent from the container image. | [admin-overview.png](./acceptance-evidence/admin-overview.png) |
| Create ASHA and Doctor; activate accounts | **PASS** | Admin users | Synthetic ASHA and Doctor accounts were created and activated through the visible UI. | [admin-home-after-staff-create.png](./acceptance-evidence/admin-home-after-staff-create.png) |
| Verify Doctor | **PASS** | Admin users | The visible Doctor verification action returned HTTP 200. | Admin action was observed in Chrome; no dedicated screenshot retained. |
| View statistics and audit logs | **PASS** | Admin overview / audit logs | Both screens were opened. The audit screen also contained pre-existing entries, so those entries are not reproduced here. | [admin-overview.png](./acceptance-evidence/admin-overview.png) |
| Grant Doctor access to synthetic Patient | **NOT TESTED** | Admin Doctor access | The grant was not completed. The additional Admin credentials supplied during UAT returned HTTP 401; no further guesses were made. The Doctor therefore had zero authorized patients. | [doctor-dashboard-no-access.png](./acceptance-evidence/doctor-dashboard-no-access.png) |
| ASHA login | **PASS** | ASHA login / overview | Synthetic ASHA login returned HTTP 200; the ASHA dashboard rendered. | [asha-dashboard.png](./acceptance-evidence/asha-dashboard.png) |
| Register synthetic Patient with consent | **PASS** | ASHA Patients | Consent was checked in the visible form; patient registration returned HTTP 201 and the patient appeared in the assigned-patient list. | [asha-patient-list.png](./acceptance-evidence/asha-patient-list.png) |
| Update Patient demographics | **FAIL** | ASHA patient details | The PATCH returned HTTP 200, but keyboard selection did not replace the existing synthetic District value. The displayed value became `UAT DistrictUAT District Updated`. This is a test-data/UI-edit failure; the synthetic record remains in that state. | [asha-patient-list.png](./acceptance-evidence/asha-patient-list.png) |
| Record Patient vitals | **PASS** | ASHA patient vitals | The visible form saved synthetic values (36.8°C, pulse 72, BP 118/76, respiratory rate 16, SpO2 98); POST returned HTTP 201 and the UI showed “Vitals saved.” | [patient-dashboard-with-vitals.png](./acceptance-evidence/patient-dashboard-with-vitals.png) |
| Upload synthetic report | **PASS** | ASHA patient report upload | Upload returned HTTP 201. The Patient Reports screen showed two PDF entries with upload timestamps and report type. The same synthetic file was submitted twice during repeated attempts. | [patient-reports.png](./acceptance-evidence/patient-reports.png), [uat-synthetic-report.pdf](./acceptance-evidence/uat-synthetic-report.pdf) |
| Schedule appointment | **NOT TESTED** | ASHA patient actions / Appointments | No appointment was created. The Doctor had no authorized patient access; ASHA’s appointment list remained empty. | [asha-appointments-empty.png](./acceptance-evidence/asha-appointments-empty.png) |
| Send ASHA message | **PASS** | ASHA patient actions / Messages | POST returned HTTP 201. The message appeared with a timestamp. The ASHA list displayed the new message as “Read” before a patient-side read was observed. | [asha-messages-and-reply.png](./acceptance-evidence/asha-messages-and-reply.png) |
| ASHA follow-up list and coordination status | **NOT TESTED** | ASHA Follow-ups | The screen loaded its empty state. There was no follow-up to view or coordinate because the Doctor flow was blocked. | [asha-followups-empty.png](./acceptance-evidence/asha-followups-empty.png) |
| ASHA patient-reply notification | **PASS** | ASHA Notifications | After the Patient replied, ASHA saw one unread “Patient reply” notification with a timestamp. | [asha-patient-reply-notification.png](./acceptance-evidence/asha-patient-reply-notification.png) |
| Doctor login | **PASS** | Doctor login / overview | Synthetic Doctor login returned HTTP 200; dashboard rendered. | [doctor-dashboard-no-access.png](./acceptance-evidence/doctor-dashboard-no-access.png) |
| Doctor patient-access boundary | **PASS (UI boundary only)** | Doctor Patients | With no grant, the dashboard showed 0 authorized patients and the Patients tab showed “No records found.” No direct cross-patient endpoint probe was performed. | [doctor-patients-empty.png](./acceptance-evidence/doctor-patients-empty.png) |
| Confirm appointment; consultation; prescription/finalization; follow-up; attendance; patient history/reports | **NOT TESTED** | Doctor workspace | These workflows could not be reached because the Doctor had no authorized patient and no appointment. | [doctor-patients-empty.png](./acceptance-evidence/doctor-patients-empty.png) |
| Patient activation and login | **PASS** | Patient activation / login | The visible activation form returned HTTP 200; subsequent Patient login returned HTTP 200 and the Patient dashboard rendered. The dashboard nevertheless reported account status `PENDING_ACTIVATION`. | [patient-dashboard-initial.png](./acceptance-evidence/patient-dashboard-initial.png) |
| Patient dashboard and vitals | **PASS** | Patient Overview | Patient identity and dashboard rendered; after ASHA recorded vitals, the Patient dashboard reflected the synthetic clinical summary. | [patient-dashboard-with-vitals.png](./acceptance-evidence/patient-dashboard-with-vitals.png) |
| Patient prescriptions | **NOT TESTED** | Patient Prescriptions | No prescription could be created because the Doctor had no authorized patient. |
| Patient upcoming follow-ups | **PASS (empty state)** | Patient Follow-ups | The screen displayed “You have no upcoming follow-ups.” No follow-up workflow was available to verify. |
| Patient reports list | **PASS** | Patient Reports | Two PDF reports were listed by name, type, and upload time. | [patient-reports.png](./acceptance-evidence/patient-reports.png) |
| Authenticated report retrieval | **PASS** | Patient Reports | Clicking the visible download action made an authenticated GET request that returned HTTP 200 with `Content-Type: application/pdf`. | [patient-reports.png](./acceptance-evidence/patient-reports.png) |
| Save downloaded report to a file | **NOT TESTED** | Patient Reports / download | The browser harness did not confirm a saved file or download event. |
| Patient message view and reply | **PASS** | Patient Messages | Patient saw the ASHA message with timestamp; reply POST returned HTTP 201 and the reply later appeared in ASHA Messages. | [asha-messages-and-reply.png](./acceptance-evidence/asha-messages-and-reply.png) |
| Patient notifications | **PASS** | Patient Notifications | UI showed three unread notifications: the new ASHA message and two report-upload notifications. Marking a notification read returned HTTP 200. | [patient-notifications.png](./acceptance-evidence/patient-notifications.png) |
| Patient-reported attendance / facility-confirmed attendance | **NOT TESTED** | Patient / Doctor appointments | No appointment existed, so neither self-report nor facility confirmation could be exercised. |
| Invalid login | **PASS** | Login | Invalid synthetic credentials returned HTTP 401 and the UI displayed “Invalid phone number or password.” | [invalid-login.png](./acceptance-evidence/invalid-login.png) |
| Expired-session behavior | **NOT TESTED** | Authentication | A real token-expiry scenario was not exercised. Clearing local browser credentials to switch test roles produced a 401 and returned to login; that is not an expired-token test. |
| Logout and dialog-dismissal stability | **FAIL** | Patient sign-out; ASHA demographic dialog | Patient sign-out produced a Flutter red error screen (`_dependents.isEmpty is not true`, `framework.dart:6079:14`); reloading restored the Patient session. Dismissing an ASHA demographic dialog produced the same assertion. Test-role switching required clearing only the synthetic browser session credentials. | [patient-logout-crash.png](./acceptance-evidence/patient-logout-crash.png), [asha-demographics-dialog-crash.png](./acceptance-evidence/asha-demographics-dialog-crash.png) |
| Unauthorized Patient access / unassigned ASHA | **NOT TESTED** | Access control | No second synthetic patient or unassigned ASHA fixture was available; no unrelated patient data was accessed. |
| Invalid report upload / missing report / duplicate appointment / invalid form input | **NOT TESTED** | ASHA / Patient forms | These negative cases were not exercised. The demographic edit issue above was an unintended text-replacement result, not a deliberate invalid-input validation test. |

## Complete synthetic journey

| Step | Result | Evidence / notes |
|---|---|---|
| Admin creates/activates ASHA and Doctor; verifies Doctor | **PASS** | Staff accounts were created and activated through Admin UI; verification action returned HTTP 200. |
| ASHA registers Patient with consent and records vitals | **PASS** | Registration and vitals were persisted and visible in the UI. Demographic edit had the failure described above. |
| ASHA schedules appointment | **NOT TESTED (blocked)** | Doctor had no patient-access grant; no appointment was created. |
| Doctor consults, creates/finalizes prescription, schedules follow-up | **NOT TESTED** | Blocked by missing patient access and appointment. |
| ASHA coordinates follow-up | **NOT TESTED** | No follow-up existed to coordinate. |
| ASHA sends message | **PASS** | Message sent successfully and appeared in the Patient/ASHA message views. |
| Patient replies and views report | **PASS** | Reply appeared in ASHA Messages; report list and authenticated PDF response were observed. |
| Patient reports attendance; Doctor confirms attendance | **NOT TESTED** | No appointment existed. |

**End-to-end verdict: FAIL / INCOMPLETE.** The appointment/access-grant dependency prevented the remaining clinical workflow from being tested. No HTTP 200 alone is treated as proof of completion; outcomes above are based on visible Chrome screens plus observed request results.

## Issues and smallest safe next steps

1. **Flutter lifecycle assertion on sign-out and dialog dismissal.** Reproduce the affected routes, inspect navigation/context disposal around the async action, and add a focused browser/widget regression test that asserts sign-out reaches login and clears stored credentials. Do not treat the role-switch cleanup as a passing logout.
2. **Patient account status remains `PENDING_ACTIVATION` after successful activation and login.** Check the Patient status source/mapping and update it consistently; verify the visible status after activation.
3. **Message read status appears premature.** The ASHA message was labeled “Read” before a Patient-side read was observed. Verify that read status is based on the recipient’s read timestamp, then test unread-to-read transitions in both roles.
4. **Demographic editing needs a deterministic replacement interaction.** The tested District edit appended rather than replaced existing text. Re-run with a reliable select/clear flow; inspect any product-side issue only if a normal user cannot replace the field. Restore the synthetic test record to a clean value after review.
5. **Celery container health check is misleading.** Give worker and scheduler Celery-appropriate health checks (for example `inspect ping`) or remove the inherited HTTP probe; do not infer process failure from the current `unhealthy` flag.
6. **Admin access grant is still required for acceptance.** Obtain working local synthetic Admin access, grant the Doctor access to the synthetic Patient through the Admin UI, then rerun the blocked appointment/consultation/prescription/follow-up/attendance journey.
7. **Repeated report upload produced duplicate synthetic report entries.** This was caused by repeated UAT submission; no application defect is claimed. Avoid repeated submit during rerun and decide whether the synthetic duplicate records should be retained or cleaned up.

## Evidence index

Screenshots are stored in [`acceptance-evidence/`](./acceptance-evidence/). The unrelated audit-log screenshot is intentionally not linked because it contains pre-existing entries outside this synthetic UAT.
