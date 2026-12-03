# Chikitshaa frontend/backend compatibility

This audit compares the Flutter calls in `lib/` with the registered FastAPI routes under `Backend/app/api/v1/endpoints/`. The API base URL is configured with `--dart-define=API_BASE_URL=...`; no backend credentials or `.env` values are copied into the frontend.

`✅` means the frontend has a matching call and presentation/action. `◐` means the route is called but the UI is generic or only partially exposes the workflow. `—` means the backend route exists but the frontend has no current integration. `Gap` records a backend limitation rather than inventing a client-side workaround.

| Frontend feature | Backend endpoint | Method | Required request fields | Expected response fields | Auth | Role | Status | Missing backend functionality |
|---|---|---:|---|---|---|---|---|---|
| Login | `/api/v1/auth/login` | POST | `phone`, `password` | `access_token`, `refresh_token`, token metadata | No | Any active user | ✅ | None |
| Restore current session | `/api/v1/users/me` | GET | — | `user_id`, `full_name`, `phone`, `role`, `preferred_language` | Bearer | Any | ✅ | None |
| Refresh session | `/api/v1/auth/refresh` | POST | `token` | New access and refresh tokens | No | Valid refresh session | ✅ | None |
| Logout | `/api/v1/auth/logout` | POST | `token` | Confirmation | No | Valid refresh session | ✅ | None |
| Activate account | `/api/v1/auth/activate` | POST | `token`, `new_password` | Confirmation | No | Pending account | ✅ | Token delivery is backend/provider dependent |
| Password reset | `/api/v1/auth/password-reset/request`, `/confirm` | POST | `phone`; then `token`, `new_password` | Confirmation | No | Eligible user | ✅ | Token delivery is backend/provider dependent |
| ASHA profile | `/api/v1/asha/profile` | GET | — | `id`, `worker_code`, `village`, `district`, `state` | Bearer | ASHA | ✅ | No aggregate dashboard route |
| Register patient | `/api/v1/asha/patients` | POST | `full_name`, `phone`, consent and profile fields | Patient identity/status fields | Bearer | ASHA | ✅ | Activation token is only returned in development/test delivery mode |
| Assigned patients | `/api/v1/asha/patients` | GET | optional `search`, `page`, `page_size` | `items`, `total`, pagination fields and patient profile data | Bearer | ASHA | ✅ | None |
| Update patient demographics | `/api/v1/asha/patients/{patient_id}` | PATCH | Supported fields from `PatientUpdate` | Patient profile | Bearer | ASHA assignment | — | Frontend patient detail/edit form is not yet wired |
| Record vitals | `/api/v1/asha/patients/{patient_id}/vitals` | POST | Supported vital fields and optional notes | Vital record | Bearer | ASHA assignment | ✅ | None |
| Upload medical report | `/api/v1/asha/patients/{patient_id}/reports` | POST multipart | `file` | Report metadata | Bearer | ASHA assignment | ✅ | Download/view UI is not yet exposed |
| ASHA appointments | `/api/v1/asha/appointments` | GET | — | Appointment records | Bearer | ASHA | ✅ | No ASHA follow-up list/status routes |
| Create appointment | `/api/v1/asha/patients/{patient_id}/appointments` | POST | `scheduled_at`, optional `doctor_id`, `reason`, `notes` | Appointment record/status | Bearer | ASHA assignment | ✅ | No doctor-directory endpoint; UUID is entered manually |
| Patient messages | `/api/v1/asha/patients/{patient_id}/messages` | POST | `body` | Message record | Bearer | ASHA assignment | ✅ | No ASHA outbound message history route |
| Doctor authorized patients | `/api/v1/doctors/patients` | GET | — | Authorized patient records | Bearer | DOCTOR | ✅ | None |
| Doctor appointments | `/api/v1/doctors/appointments` | GET | — | Appointment records | Bearer | DOCTOR | ✅ | None |
| Appointment status | `/api/v1/doctors/appointments/{appointment_id}/status` | PATCH | `status`, optional `note` | Updated appointment | Bearer | DOCTOR | ✅ | Backend is authoritative for allowed transitions |
| Consultation | `/api/v1/doctors/appointments/{appointment_id}/consultation` | POST | `diagnosis`, `treatment_plan`, optional `notes` | Consultation record | Bearer | DOCTOR + grant | ✅ | Finalized records cannot be silently overwritten; UI only creates |
| Prescription | `/api/v1/doctors/consultations/{consultation_id}/prescription` | POST | `items[]` with medicine, dosage, frequency, duration | Prescription identity/status | Bearer | DOCTOR + grant | ✅ | Frontend currently adds one item per dialog; backend supports structured items |
| Finalize prescription | `/api/v1/doctors/prescriptions/{prescription_id}/finalize` | POST | — | Finalized prescription | Bearer | DOCTOR + grant | ✅ | None |
| Doctor follow-up | `/api/v1/doctors/patients/{patient_id}/follow-ups` | POST | `due_at`, optional `notes` | Follow-up record | Bearer | DOCTOR + grant | ✅ | No list/update/complete follow-up route |
| Patient profile | `/api/v1/patients/me/profile` | GET | — | Patient profile plus assigned ASHA summary | Bearer | PATIENT | ✅ | Patient self-edit is not supported by the backend |
| Patient dashboard | `/api/v1/patients/me/dashboard` | GET | — | Patient ID/status, latest vitals, upcoming appointments with doctor summary | Bearer | PATIENT | ✅ | No dedicated aggregate statistics route |
| Patient appointments | `/api/v1/patients/me/appointments` | GET | — | Appointment records with doctor summary | Bearer | PATIENT | ✅ | Attendance reporting route is not present |
| Patient prescriptions | `/api/v1/patients/me/prescriptions` | GET | — | Finalized prescriptions, items and doctor summary | Bearer | PATIENT | ✅ | Draft prescriptions are intentionally excluded |
| Patient treatment history | `/api/v1/patients/me/treatment-history` plus protected patient record reads | GET | — | Consultations, finalized prescriptions, follow-ups, vitals, medical history, allergies and medications | Bearer | PATIENT | ✅ | Patient record reads use the self-owned patient ID with backend ownership enforcement |
| Patient messages | `/api/v1/patients/me/messages` | GET | — | Message records | Bearer | PATIENT | ✅ | Patient send/reply route is not present |
| Patient notifications | `/api/v1/patients/me/notifications`, `/api/v1/patients/me/notifications/{id}/read` | GET, PATCH | — | Notifications and read status | Bearer | PATIENT | ✅ | Unread count is computed from the patient notification list |
| Patient reports | `/api/v1/patients/{patient_id}/reports`, `/api/v1/patients/{patient_id}/reports/{report_id}` | GET | — | Report metadata and authenticated file bytes/redirect | Bearer | PATIENT self | ✅ | UI retrieves bytes securely; public URLs are not exposed |
| Admin statistics | `/api/v1/admin/statistics` | GET | — | total/active/inactive accounts, patient/doctor/ASHA/appointment counts, verified/pending doctors, recent audit activity | Bearer | ADMIN | ✅ | No clinical-record data is included |
| Admin staff creation | `/api/v1/admin/admins`, `/doctors`, `/asha-workers` | POST | Staff profile fields | IDs, codes, verification/status | Bearer | ADMIN | ✅ | Activation delivery depends on backend provider |
| Admin users | `/api/v1/admin/users` | GET | optional `search`, `role` | Safe account/profile status data, doctor/ASHA profile summaries | Bearer | ADMIN | ✅ | List is capped at 500; status filtering is client-side |
| Admin account status | `/api/v1/admin/users/{user_id}/status` | PATCH | query `is_active` | User ID/status | Bearer | ADMIN | ✅ | Self-deactivation is rejected; assignments are preserved |
| Admin doctor verification | `/api/v1/admin/doctors/{doctor_id}/verify` | PATCH | — | Doctor ID/verification | Bearer | ADMIN | ✅ | No doctor profile edit route |
| Admin access grants | `/api/v1/admin/doctor-access`, `/patients/{patient_id}/doctor-access` | GET, POST; DELETE | `doctor_id`, optional `expires_at`; delete `grant_id` | Grant/revocation data | Bearer | ADMIN | ✅ | Results capped at 200; filtering is client-side |
| Admin audit logs | `/api/v1/admin/audit-logs` | GET | — | Audit log records | Bearer | ADMIN | ✅ | Results capped at 200; filtering is client-side |

## Verified Phase 5 Admin mapping

The Admin rows in the original matrix above reflect an earlier integration pass. The current verified Admin UI uses these routes:

| Admin feature | Endpoint | Method | Integration and safeguards |
|---|---|---|---|
| Authenticated profile | `/api/v1/users/me` | GET | Backend role is authoritative; session refresh/logout use the shared auth client |
| Overview and recent activity | `/api/v1/admin/statistics` | GET | Real counts and recent action/actor/target/time; no clinical data |
| Search, role filter and safe profiles | `/api/v1/admin/users`, `/api/v1/admin/users/{user_id}` | GET | Includes staff summaries and patient ID/code only; credentials and clinical records are omitted |
| Create Doctor or ASHA account | `/api/v1/admin/doctors`, `/api/v1/admin/asha-workers` | POST | Admin-only, validated fields, uniqueness checks, activation handled by configured provider |
| Edit permitted profile fields | `/api/v1/admin/users/{user_id}` | PATCH | Account contact/name and applicable doctor/ASHA fields only; role/status/credentials cannot be changed; audit logged |
| Activate/deactivate | `/api/v1/admin/users/{user_id}/status` | PATCH | Admin-only, self-deactivation rejected, assignments preserved, action audited |
| Verify Doctor | `/api/v1/admin/doctors/{doctor_id}/verify` | PATCH | Admin-only and audited |
| Doctor access management | `/api/v1/admin/doctor-access`, `/api/v1/admin/patients/{patient_id}/doctor-access` | GET, POST | Grant metadata only; active verified doctor and active registration consent required; expiry validated |
| Revoke Doctor access | `/api/v1/admin/patients/{patient_id}/doctor-access/{grant_id}` | DELETE | Admin-only, revocation is timestamped/audited and visible in the access list |
| Audit history | `/api/v1/admin/audit-logs` | GET | Action, actor, target and timestamp; sensitive metadata is not serialized |

Every `/admin` route enforces `ADMIN` on the backend. The Admin workspace does not provide patient clinical-record reads. Doctor access grants use the same registration-consent helper as clinical authorization: an explicitly revoked consent blocks a grant, while the helper's existing legacy behavior for patients with no consent row is preserved.

## Compatibility conclusions

- The frontend uses secure storage for access and refresh tokens and never treats a patient ID as a password.
- Backend role and record-level authorization remain authoritative. The frontend does not grant access based on navigation state.
- The legacy Supervisor workspace is not a backend role; it is mapped to `ADMIN` in the domain model and backend-driven home navigation.
- The backend does not expose a separate patient attendance-reporting endpoint, so the client does not add one. Patient-reported, facility-confirmed, and completed consultation states must remain distinct.
- Flutter Web requires backend CORS for the deployed frontend origin or a same-origin reverse proxy. This is an operational backend configuration gap, not a frontend endpoint mismatch.

## Redesigned workspace presentation

- The responsive workspace shell, role-specific summaries, branded authentication screens, and shared search/status controls are presentation changes; existing login, activation, reset, and role authorization contracts are unchanged.
- Patient timelines are assembled from the authorized appointment, treatment-history, report, vitals, and condition-statement responses. There is no dedicated timeline endpoint, and the UI does not broaden record access.
- ASHA patient search and pagination use the backend query parameters. Admin audit-log and doctor-access search/status controls operate only on the records returned by their existing list endpoints; those routes currently provide no query filtering or pagination.
- Admin summary cards and role distribution use returned backend statistics; historical trends are unavailable because the API does not provide time-series metrics. The Overview has a live `/health` check that reports API service status only, not database or whole-platform health.
- `AssistantComingSoonScreen` remains an unconnected placeholder, and the legacy workspace/demo state modules are not used by the active authenticated shell.
