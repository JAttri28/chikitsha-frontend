# Features by role

This document includes descriptions of the original in-memory demo workflows. Supported authenticated workflows now use the FastAPI backend; role authorization remains server-enforced. See [INTEGRATION.md](../INTEGRATION.md) for current API coverage and limitations.

## ASHA Worker

### Screens

- **Home:** sample care metrics, upcoming appointments, and recent activity.
- **Patients:** patient list with search by name, village, or mobile; patient details; patient registration form.
- **Referrals:** referral list and a form for patient, reason, observations, destination, priority, and optional appointment.
- **Follow-ups:** pending/completed tasks, scheduling, and completion notes.
- **Profile:** demo identity summary.

### Actions and workflow

The ASHA role can add a patient to the in-memory collection, create a referral, schedule a follow-up, and mark follow-ups complete. Adding a patient/referral/follow-up adds a corresponding sample activity entry.

### Limitations

Patient document upload is explicitly unavailable. Patient entries cannot be edited or deleted from the shown workspace. Data is neither synchronized nor saved across app restarts. Activity points are illustrative counts only.

## Patient

### Screens

- **Home:** sample profile, active referrals, next appointment, clinician-entered summaries, follow-up reminders, and health profile.
- **Referrals:** referrals associated with the selected patient and their current status.
- **Records:** referral-based health timeline, consultation details where present, and sample report labels.
- **Assistant:** backend-backed AI Health Agent; patient access requires AI data-processing consent.
- **Profile:** temporary demo session information.

### Actions and workflow

When attendance is unconfirmed, a patient can select **I attended**. This changes only the attendance source to patient-reported. The patient can view referral status and available documented notes; the UI does not let the patient enter a clinician note.

### Limitations

Some legacy demo screens still show sample data. Integrated patient workflows use the authenticated backend; the AI Health Agent is not a substitute for professional medical judgment.

## Doctor

### Screens

- **Home:** sample clinical metrics, referrals needing attention, and recently completed items.
- **Referrals:** referral details and consultation workflow.
- **Patients:** read-only patient list and detail dialogs.
- **History:** completed sample consultations.
- **Profile:** temporary demo session information.

### Actions and workflow

The doctor can open an eligible referral, confirm facility attendance, mark a consultation as having occurred (leaving documentation pending), and enter a consultation summary, diagnosis, prescription, and follow-up recommendation. Saving a non-empty summary records the entered fields and marks the referral completed in local state. The controller rejects an attempt to mark consultation occurred unless facility attendance is confirmed and the referral is in the expected attendance-confirmed status.

### Limitations

This is not a clinical record system and does not provide clinician identity or facility authorization, an audit trail, data validation beyond the demo form, prescribing integrations, or persistence. Notes are user-entered demo text; no AI-generated suggestions are provided.

## Supervisor (administrative oversight)

The code defines the fourth role as `UserRole.supervisor`. There is no separately implemented `Administrator` role. The supervisor screen is limited to sample operational oversight and should not be treated as a real administrative console.

### Screens

- **Overview:** sample counts for workers, patients, referral states, and follow-up completion; cases needing attention.
- **Workers:** a hard-coded list of sample ASHA worker summaries and a detail dialog.
- **Referrals:** referral states with actions to assign a follow-up or escalate an open referral.
- **Activity:** local sample event list and illustrative activity points.
- **Profile:** temporary demo session information.

### Actions and workflow

For open referrals, the supervisor can add a follow-up action assigned to the ASHA team (with a next-day due date) or add an escalation note and change the referral status to escalated. The worker list and associated counts/percentages are static demonstration data.

### Limitations

There is no user/role administration, real worker assignment service, program database, payroll or reward calculation, permission enforcement, reporting export, or persistent audit history. Displayed metrics and points must not be interpreted as government payment, employment, or compensation data.
