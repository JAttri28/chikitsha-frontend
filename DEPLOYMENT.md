# Railway deployment

The backend runs on Railway as PostgreSQL, Redis, a FastAPI API, a Celery
worker, and a Celery scheduler. Flutter Web deploys separately to the existing
Cloudflare Pages project `swasthyasetu-frontend` through
[the GitHub Actions workflow](./.github/workflows/deploy-cloudflare-pages.yml).
No Railway frontend service is used. This guide describes configuration only;
it does not create resources, run migrations, or send messages.

## Railway services

Create these services in one Railway project:

| Service | Source / root | Command | Health |
| --- | --- | --- | --- |
| `Postgres` | Railway PostgreSQL plugin | Plugin-managed | Plugin-managed |
| `Redis` | Railway Redis plugin | Plugin-managed | Plugin-managed |
| `Backend` | Repository, root `Backend`, Dockerfile `Dockerfile` | Keep Dockerfile command | `/ready` |
| `Worker` | Same repository and `Backend` root/Dockerfile | `celery -A app.worker.celery_app:celery_app worker --loglevel=info --concurrency=2` | No HTTP check |
| `Scheduler` | Same repository and `Backend` root/Dockerfile | `celery -A app.worker.celery_app:celery_app beat --loglevel=info` | No HTTP check |

Use one scheduler replica. Configure worker and scheduler commands as Railway
service overrides; do not assign either a port or HTTP health check. The API
binds to Railway's `PORT`; `/health` is a liveness check and `/ready` checks
PostgreSQL and Redis.

## Backend variables

Set shared variables on the API, worker, and scheduler where relevant. Use
Railway's service references for managed dependencies:

```text
APP_ENV=production
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
TOKEN_DELIVERY_MODE=provider
ENABLE_DEV_TOKEN_EXPOSURE=false
OPENSMS_ENABLED=false
SMS_PROVIDER=none
STORAGE_PROVIDER=azure_blob
AI_AGENT_ENABLED=false
```

Set secrets directly in Railway's Variables UI; never add real values to source,
deployment documentation, Flutter build arguments, or logs.

| Variable | Purpose |
| --- | --- |
| `JWT_SECRET_KEY` | Stable signing secret shared by API replicas. Rotating it invalidates existing sessions. |
| `OTP_HMAC_SECRET` | Separate stable OTP-hashing secret shared by API replicas. |
| `CORS_ALLOWED_ORIGINS` | Exact deployed frontend origin on the API service; no path, trailing slash, or wildcard. |
| `SMS_PROVIDER` | `none` until approved, or `twilio` for approved production delivery. |
| `TWILIO_ACCOUNT_SID` | Hosted SMS account identifier. |
| `TWILIO_AUTH_TOKEN` | Hosted SMS credential; keep secret. |
| `TWILIO_FROM_NUMBER` | Sender approved for destination and message type. |
| `AZURE_STORAGE_ACCOUNT_URL` | HTTPS URL of the Azure Storage account. |
| `AZURE_STORAGE_ACCOUNT_KEY` | Azure Storage credential; keep secret. |
| `AZURE_STORAGE_CONTAINER` | Private report container; defaults to `medical-reports`. |
| `STORAGE_SIGNED_URL_TTL_SECONDS` | Short-lived report URL lifetime; defaults to `300`. |

The application normalizes Railway `postgres://` and `postgresql://` URLs to the
installed `psycopg` driver. `POSTGRES_PASSWORD` is optional for Railway-managed
PostgreSQL; the `POSTGRES_*` and `BACKEND_PORT` settings are for local Compose.
The SQLAlchemy pool is bounded, so budget connections across API, worker, and
scheduler replicas before scaling.

Keep optional providers disabled until configured and reviewed. SMTP credentials
belong in Railway secrets. AI is disabled by default; enable only after
data-processing and patient-consent review. Retain the OTP, activation, refresh,
and password-reset security settings in
[Backend/app/core/config.py](./Backend/app/core/config.py).

### SMS and OpenSMS

The backend selects one provider: `none`, development-only `opensms`, or
production-only `twilio`. Twilio is blocked outside `APP_ENV=production`.
Before production SMS is enabled, verify Indian destination support, approved
sender identity, DLT templates, user consent, and applicable healthcare
messaging rules. Provider acceptance is not proof of handset delivery.

Do not configure the phone's OpenSMS URL or API key in Railway. OpenSMS is only
for an explicitly enabled development backend reachable over the private
Tailscale network:

```text
APP_ENV=development
SMS_PROVIDER=opensms
OPENSMS_ENABLED=true
OPENSMS_BASE_URL=<private development gateway URL>
OPENSMS_API_KEY=<development-only secret>
OPENSMS_TIMEOUT_SECONDS=10
```

Flutter sends authentication requests only to FastAPI. It never receives
OpenSMS credentials or calls OpenSMS directly. OTP eligibility, Indian mobile
validation, hashing, Redis expiry, cooldowns, throttles, verification attempt
limits, and ADMIN OTP restrictions remain enforced by the backend.

## Cloudflare Pages and GitHub Actions

The workflow builds Flutter Web at the repository root with Flutter `3.47.9`,
requires an HTTPS `API_BASE_URL`, and publishes `build/web` to the existing
`swasthyasetu-frontend` project. Pushes to `main` deploy production; manual
dispatch deploys the selected branch as a preview. Since this project is
Git-connected, keep Cloudflare automatic Git deployments disabled while using
the Wrangler Direct Upload workflow to prevent competing deployments. The
frontend requires no Firebase credentials.

In GitHub **Settings → Secrets and variables → Actions**, add:

| Secret | Value |
| --- | --- |
| `API_BASE_URL` | `https://swasthyasetu-production-465f3207.up.railway.app/api/v1` (no credentials, query, or fragment). |
| `CLOUDFLARE_API_TOKEN` | Custom token scoped to the account and Cloudflare Pages edit permission. |
| `CLOUDFLARE_ACCOUNT_ID` | Account that owns the Pages project. |

Create the Cloudflare token with **Account → Cloudflare Pages → Edit**, scoped
only to the account hosting this project. Save values directly as GitHub
secrets. The workflow's GitHub permissions are limited to repository read and
deployment status write.

Set `API_BASE_URL` as a GitHub Actions secret and configure the exact Pages
origin in `CORS_ALLOWED_ORIGINS` on the Railway API service before deploying the
frontend. Keep frontend and backend traffic on HTTPS.

## Migrations and administrator setup

Do not run schema changes during app startup. Before applying a migration,
confirm the target database and current Alembic revision, create and verify a
restorable backup, review the migration and release plan, then run
`alembic current` and `alembic upgrade head` once using the deployed backend
image and the same `DATABASE_URL`.

Never reset PostgreSQL or delete its volume to resolve a migration issue. Do not
run `bootstrap_admin.py` where an ADMIN account already exists. For an empty
installation only, use the controlled first-admin onboarding procedure in a
secure local terminal.

## Rollout order

1. Verify the existing PostgreSQL and Redis services and their private
   references.
2. Configure backend variables, including the exact CORS origin on the API
   service, and wait for the API deployment to pass `/ready`.
3. Configure one Celery worker and one scheduler.
4. Configure GitHub and Cloudflare secrets, keep automatic Cloudflare Git
   deployments disabled, then deploy the frontend with Wrangler.
5. Verify the Pages frontend can reach the Railway API over HTTPS.
6. Configure private report storage and verify with approved non-production data.
7. Enable an approved SMS provider only after compliance and operational review.

Do not send real SMS, change an existing administrator, or alter existing data
as part of deployment setup.
