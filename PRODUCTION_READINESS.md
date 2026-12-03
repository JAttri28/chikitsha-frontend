# Production readiness

This is a source-configuration review for the Cloudflare Pages frontend and
Railway backend described in [DEPLOYMENT.md](./DEPLOYMENT.md). No Railway
resources were provisioned, no Cloudflare deployment was made, no database or
account was changed, no migration was run, no SMS was sent, and no automated
tests were run.

## Implemented

- Flutter Web deployment workflow builds with Flutter `3.47.9` and deploys
  `build/web` to the existing `swasthyasetu-frontend` Cloudflare Pages project.
- The frontend requires a supplied HTTPS `API_BASE_URL` for release builds and
  has no Firebase SDK, initialization, or Phone Authentication dependency.
- Login, OTP request and verification, access/refresh sessions, and logout use
  FastAPI. FastAPI selects the configured backend SMS provider; Flutter never
  calls OpenSMS.
- FastAPI supports Railway's injected `PORT`; `/health` and dependency-aware
  `/ready` remain available. PostgreSQL URL normalization and bounded
  connection-pool settings support managed Railway PostgreSQL.
- Production API docs, ReDoc, and OpenAPI endpoints are disabled.
- OpenSMS is available only when explicitly selected and enabled in
  development. Twilio is restricted to production. Provider logs omit message
  bodies, destinations, credentials, and provider response bodies.
- Secret-valued SMTP, Twilio, and Azure Blob settings are unwrapped only at
  provider boundaries. `bootstrap_admin.py` is intended only for controlled
  first-admin setup and must not be used when an ADMIN already exists.

## Protections retained

- OTP account eligibility, role rules, Indian mobile validation, hashing,
  Redis expiry, request throttles, resend cooldown, verification attempt limits,
  and ADMIN OTP restrictions remain backend-enforced.
- Password authentication, refresh-session behavior, account IDs, role
  permissions, and associated records are unchanged.
- Clinical report authorization, file checks, Azure Blob integration, and
  short-lived read SAS URLs remain in the application.
- AI remains disabled by default; production CORS must use exact origins and
  rejects wildcard origins.

## Required before production traffic

- [ ] Configure the Railway services and Cloudflare Pages secrets in
  [DEPLOYMENT.md](./DEPLOYMENT.md), without committing credentials.
- [ ] Set stable, separate `JWT_SECRET_KEY` and `OTP_HMAC_SECRET` values shared
  by API replicas.
- [ ] Configure the HTTPS `API_BASE_URL`, Cloudflare token/account ID, custom
  domains, and exact backend CORS origin.
- [ ] Review Railway PostgreSQL/Redis connectivity and connection limits.
- [ ] Back up and restore-test the database before any reviewed migration.
- [ ] Configure private Azure Blob storage and verify authorization and SAS
  expiry using approved test data.
- [ ] Keep SMS set to `none` until a production provider is approved. Before
  enabling Twilio, verify Indian delivery, DLT requirements, sender identity,
  consent, costs, and delivery-status handling.
- [ ] Keep SMTP and AI disabled until their security, data-processing, consent,
  and operational requirements are reviewed.
- [ ] Verify monitoring, alerting, rate limiting, incident response, and
  restore procedures without logging credentials, patient data, OTPs, or
  message bodies.
- [ ] Confirm the deployed schema and administrator state with authorized
  operators. Never create a duplicate administrator or reset existing data.

## Validation and limitations

- Automated tests were not run during this deployment preparation.
- The workflow has not run from `main`; the production deployment is pending.
- Required GitHub Actions secret names were verified without reading values.
  Cloudflare publishing and live browser rendering remain unverified.
- Railway variables, service names, domains, networking, billing, quotas,
  backup retention, and provider availability are external setup tasks and
  have not been verified from this workspace.
- India SMS and DLT requirements depend on the provider account, sender,
  message category, templates, consent, and recipient network; verify them
  before enabling production OTP delivery.
