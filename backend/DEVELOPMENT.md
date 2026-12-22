# MMS Backend Development Setup

## Teacher Lesson Text Resources

My courses -> open a lesson -> Add text resource supports a title, plain-text
editor, preview and save. This also works from the inline course lesson player.
Resources default to locked; the author can enable availability to course learners
before saving. Existing course, programme and publication access rules still apply.
Opening a resource never records achievement or lesson completion.

`POST /api/courses/lessons/:lessonId/text-resources` accepts `title`, `text`
(up to 50,000 characters), and `visibility` (`LOCKED` or `FREE`). Only a madrasa
administrator or the course's assigned teacher can create one. Text files use
opaque organization-bound keys and signed delivery with access rechecks.
`LESSON_MEDIA_DIR` defaults to `~/.afaq/lesson-media`. Keep this directory private,
persistent and backed up together with the database; all API replicas must share
it. No public static-file mapping is needed. Failed database saves remove the
new file. Existing lesson assets and demo samples are not replaced.

This increment implements text authoring, not file upload. Video, audio, image
and PDF file selection, streaming upload progress, scanning and remote object
storage are not connected to this editor yet. School-admin authoring UI is also
not added by this increment; the endpoint supports that existing role.

## Independent Learner Workspace Demo

From `backend`, run `node scripts/prepare-learner-workspace-demo.mjs --confirm-local-development`.
This adds a published, free synthetic course for `COURSE_STUDENT` in the existing
`demo-madrasa`, with three lessons and bundled video, audio, PDF and text samples.
It reuses the existing technology subject and administrator; reruns keep the
existing demo unchanged. It does not reset accounts, drafts, assignments or progress.
The command rejects production and non-local database configurations.

Embedded My courses opens an available course automatically, preferring a resume
candidate. Use My courses inside the lesson workspace to return to the catalogue.
Empty or locked catalogues do not auto-open a lesson. Viewing media does not save
completion. Local sample delivery is development-only and still checks the signed
link, learner, programme, publication and asset access before serving the file.

## Company Account Read Access

### IT Session Inspection

The IT `Sessions` page reads `/api/platform/security-sessions` with separate
platform and madrasa account groups and pagination. Only active IT_SECURITY
accounts can search these groups by account name, role or IP using `q` (up to
100 characters). Madrasa names are searchable in the madrasa group. Filtering
is applied on the server before pagination, including `filter=current` and
`filter=other` (the default is `all`).
Current refers to the inspecting IT login, not an online-presence signal;
the madrasa group therefore has no current platform session. Only active IT_SECURITY
accounts have `platform.session.inspect`; other roles retain their existing
own-session access. Responses include account, role, scope, timestamps and the
IP observed at login or token renewal, never tokens or password hashes.
Older sessions show `Not recorded` until a new login or renewal records an IP.
IP capture uses the server-resolved request IP; configure trusted proxies
correctly before deployment rather than trusting arbitrary forwarded headers.
Madrasa entries represent unrevoked, unexpired refresh credentials, not live
device presence. Cross-account revocation and device trust are not implemented.
The IP metadata migration is additive and does not reset demo records.

### Institution Overview

The Superadmin overview includes registered madrasa and learner totals, active
teacher accounts, and the current UTC month's lesson deliveries and non-void Quran
observations. "Madrasas with records" deduplicates madrasas across these two
sources; it is not a monthly submission count or learner attainment measure.
The directory preview shows the first six registered madrasas by name. Confirmed
monthly donation receipts and commitments due that month are separate and grouped
by currency. Open support notes are current, not restricted to the reporting month.
Monthly submission tracking and individual madrasa deep links from this preview
are not implemented; use View all madrasas to open the directory.

IT Security can open Company accounts and inspect account access history.
The server rechecks the active platform account and grants `platform.account.read`;
directory responses exclude password hashes and MFA secrets. This is read-only:
IT has not been granted disable/restore or curriculum-edit permissions.
Superadmin navigation no longer exposes company accounts, audit history or sessions.
Legacy Superadmin backend lifecycle permissions are unchanged pending a separate
account-administration policy; they have not been transferred to IT.

## 1. Purpose

This guide starts the local development infrastructure for MMS backend.

Services provided:
- Host MariaDB on `127.0.0.1:3306`
- Redis on `127.0.0.1:6379`

The defaults match [`.env.example`](./.env.example).

---

## 2. Start Infrastructure

From the repository root:

Start Redis:

```bash
docker compose up -d
```

If your machine does not have the Docker Compose plugin, use the fallback script:

```bash
bash scripts/dev-infra-up.sh
```

Check status:

```bash
docker compose ps
```

Stop services:

```bash
docker compose down
```

Fallback:

```bash
bash scripts/dev-infra-down.sh
```

Only on a disposable local setup, `docker compose down -v` also deletes the Redis volume.

---

## 3. Prepare Backend Env

Create the backend env file:

```bash
cp backend/.env.example backend/.env
```

Current defaults:
- database name: `mms`
- database user: `mms_user`
- database password: `mms_password`
- database port: `3306`
- redis URL: `redis://127.0.0.1:6379`

---

## 4. Apply Migrations

From `backend/`:

```bash
npm run prisma:migrate:deploy
```

Regenerate the Prisma client after schema changes:

```bash
npm run prisma:generate
```

---

## 5. Seed First Admin

From `backend/`:

```bash
npm run seed:admin
```

Default seeded values come from `.env`:
- organization: `Demo Madrasa`
- branch: `Main Campus`
- admin email: `admin@example.com`
- admin password: `ChangeMe123!`

Change these values before seeding any shared environment. Never use the example passwords in production.

For local integration tests only, seed accountant, teacher, parent, and learner accounts on a disposable database:

```bash
npm run seed:e2e-roles
```

Do not run the E2E role seed on a shared or production database: it updates matching test users and passwords.
If a test email or phone belongs to another account, the seed stops; choose unused `E2E_*_EMAIL` and `E2E_*_PHONE` values instead.

---

## 6. Start Backend

From `backend/`:

```bash
npm run dev
```

Health check:

```bash
curl http://127.0.0.1:4000/api/health
```

Core smoke:

```bash
npm run smoke:core
```

Write smoke:

```bash
npm run smoke:write
```

Public inquiry smoke:

```bash
npm run smoke:public-inquiry
```

`smoke:write` creates timestamped QA records for guardian, student, fee structure, invoice, payment request, expense, and announcement.
`smoke:public-inquiry` submits a public admissions inquiry, verifies it appears in the secure inbox, and marks it as contacted.
Run write smoke and integration tests only against a disposable development database; they create records.

Optional overrides:
- `BASE_URL`
- `SMOKE_ADMIN_LOGIN`
- `SMOKE_ADMIN_PASSWORD`

Automated API tests:

```bash
npm test
```

This integration suite verifies authentication, role and branch boundaries, learner/course access, paid-course billing, signed media links, public inquiries, webhook safety, and reporting.

Optional test credential overrides include `TEST_ADMIN_LOGIN`, `TEST_ADMIN_PASSWORD`, and matching `TEST_ACCOUNTANT_*`, `TEST_TEACHER_*`, `TEST_PARENT_*`, and `TEST_LEARNER_*` variables. A local `SNIPPE_WEBHOOK_SECRET` is needed for signed webhook tests.

---

## 7. Recommended First Run Order

1. Start MariaDB host service and confirm `mms` exists on `127.0.0.1:3306`
2. `cp backend/.env.example backend/.env`
3. `docker compose up -d`
4. `cd backend`
5. `npm run prisma:migrate:deploy`
6. `npm run prisma:generate`
7. `npm run seed:admin`
8. `npm run seed:e2e-roles` (disposable local database only)
9. `npm run dev`
## Browser Sessions

Flutter web uses `/api/auth/browser/login|register|refresh|logout`.
The refresh credential is a host-only HttpOnly, SameSite=Lax session cookie,
restricted to `/api/auth/browser`; production also requires Secure/HTTPS.
Access tokens remain in memory. Native token-based auth endpoints are unchanged.

Set `WEB_APP_ORIGINS` to the exact frontend origins (comma-separated, no wildcard
or trailing slash), for example `https://school.example,https://app.school.example`.
The `APP_BASE_URL` origin is also allowed. Development additionally allows HTTP
or HTTPS loopback origins. Cookie endpoints require an allowed Origin plus
`X-MIF-Browser: 1`; responses are not cacheable.

Deploy frontend and API on the same site (prefer a same-origin API proxy) so
SameSite cookies work. Locally use the same host on both ports: Flutter normalizes
localhost/127.0.0.1 API configuration to the host used in the browser.

No database migration is required. Refresh rechecks the active account and
school; logout revokes the server token and clears the cookie. Browser registration
still creates only a LEARNER. Session restoration does not restore unsaved forms.

Cookie behavior: [MDN Set-Cookie](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Set-Cookie).
## Admin Student Record Management

The Students page uses these ADMIN-only routes:
- GET /api/admin/students/:id/record: current personal details, revision and latest
  20 recorded management changes (actor, reason and before/after values).
- POST /api/admin/students/:id/edit: revision, reason, fullName, admissionNo,
  gender (male/female/null), dob and joinedOn (YYYY-MM-DD/null), notes (string/null).
- POST /api/admin/students/:id/archive: revision and reason; ACTIVE school pupils
  become INACTIVE, with leftOn set to the current Tanzania date.
- POST /api/admin/students/:id/restore: revision and reason; INACTIVE school pupils
  become ACTIVE and leftOn is cleared.

These routes recheck the active admin, school and current branch, reject stale
revisions with 409, and save changes plus audit history in one locked transaction.
Archiving never deletes attendance, learning, guardian or financial history.
Existing class links remain; check class placement when restoring a pupil.
Online learner accounts cannot be archived/restored through these endpoints.
Editing a learner profile does not rename or disable its separate login account.

No schema migration is required. The existing registration, class-placement and
guardian-link workflows remain separate. These endpoints do not replace every
legacy student mutation or constitute full CRUD for classes, staff or finance.
## Git Repositories in This Checkout

This checkout currently contains two independent Git repositories: the project
root and backend/.git. A commit at the project root does not update the backend
repository shown separately by VS Code. Neither repository has been removed or
had its history rewritten.

After each backend step, inspect both `git status --short` (project root) and
`git -C backend status --short`. Commit the intended backend source changes in
the backend repository as well as the project-level changes in the root.
Commits are local; pushing to a remote is a separate, explicitly requested step.

The backend repository now ignores dist/, node_modules/, coverage/ and local
.env files. They remain on disk; reinstall/build with npm ci, npm run
prisma:generate and npm run build after a fresh clone. The .env.example template
is tracked. The older backend commit included .env: ignoring it now does not
erase historical copies. Rotate credentials if that history was ever shared;
any history rewrite needs a separately agreed procedure.

## Afaq Platform Governance: Foundation (7 October 2026)

Current sign-in policy: school users use their usual identifier and password;
With the server explicitly configured as `NODE_ENV=development`, Super Admin
and IT Security may sign in with their email and password alone. No enrolment
is needed for this local flow. In production, test, or if NODE_ENV is unset,
they must select **Platform staff sign-in** and supply a six-digit authenticator
code as well. Development password-only sessions cannot be restored or used
under the production policy. Never run a production server in development mode.
`/platform` is
now a compatibility alias to that same entry page, not a separate login.
`/api/auth/login` and `/api/auth/browser/login` resolve the identity once; they
reject cross-directory or multiple-school matches with a generic credential
error rather than guessing a role. Wrong/disabled company credentials never
fall back to a school account. Redis limits apply before identity lookup.
Company access tokens remain in memory and separately signed/authorized.
Browser company login also sets a host-only HttpOnly, SameSite=Lax cookie
restricted to `/api/auth/browser` (Secure in production). The origin-guarded
browser refresh endpoint restores the same verified company session after a
reload, without extending its original 15-minute lifetime. It checks account
status and server-side revocation; invalid company cookies never fall back to a
school session. Company login clears the school cookie and school login clears
the company cookie. Logout revokes the session and clears the cookie; expiry
returns to the common login page. Existing sessions must sign in once after
this update to receive the restoration cookie.
Migration `202610091200_password_company_sessions` makes the historic MFA
verification timestamp nullable for historical records. Null is not evidence of
MFA: previously issued password-only sessions are rejected, including on browser restore.

Before rollout, back up the stable `PLATFORM_MFA_ENCRYPTION_KEY` securely (64 hex
characters, distinct from signing keys). Do not replace an existing key:
enrolled accounts depend on it. In a private authorized terminal use
`ALLOW_PLATFORM_BOOTSTRAP=true npm run platform:bootstrap` in backend.
Choose ENROLL for each previously unenrolled active platform account or CREATE
for an initial Super Admin. Use a fresh cryptographically random 160-bit Base32
seed per person, enter it privately in their authenticator (SHA-1, 6 digits,
30 seconds), and confirm the code in the hidden prompt. The operator also needs
the account's current password for ENROLL. This is not an MFA reset or recovery
path. Confirm a second authorized operator can sign in; do not enable rollout
until accounts and the recovery procedure are ready. Never send seeds or codes
in tickets or logs.

School access tokens are bound to the active refresh record. After successful
online logout or rotation, a previous access token stops authorizing new API
requests. Logout follows a concurrently rotated record for that device;
logout-all revokes all active records. Pre-change access tokens require a
refresh or sign-in. Offline logout clears local state but cannot revoke a
server session until a request reaches it. No schema migration is required.

Existing school ADMIN accounts do not become Super Admins. Source changes and isolated
demo accounts are local only; the existing school database has not been upgraded.
Super Admin sees office intake/review, company account administration and office
decision history. IT alone sees technical audit, system health and setup checks.
The console does not activate approved schools.
The UI has not yet been verified against a migrated staging database.

Implemented source:

- Separate `PlatformAccount`, `TenantApplication` and `PlatformAuditEvent`
  tables in additive migration `202610071200_add_platform_governance_foundation`.
  Platform accounts default to DISABLED; school users and roles are unchanged.
- SUPER_ADMIN permissions for application intake, review and office history.
  IT_SECURITY may read platform audit and operational health. IT cannot read application contact
  information, approve schools, or perform school academic/financial operations.
- Internal `PlatformGovernanceService`: normalized intake, bounded listings,
  REQUESTED -> APPROVED or REJECTED transitions and transactional audit writes.
  Approval requires a different active Super Admin from the requester. There is
  no single-admin bypass. A decision cannot be overwritten or self-approved.
- Platform token verifier: separate issuer/audience, HS256 allowlist,
  `platform_access` token type, maximum 15-minute lifetime and current database
  role/status checks. A token must reference a matching, non-revoked database
  session with a recent MFA verification, matching issuance time and sufficient
  expiry. Login issues tokens only after password and authenticator verification.
- Separate `PlatformSession` table in migration
  `202610071300_add_platform_sessions`; logout and logout-all revoke only the
  authenticated operator's sessions and record revocation in the same transaction.
  Revocation blocks subsequent requests; requests already in flight can finish.
- MFA fields in migration `202610071400_add_platform_mfa`. Authenticator secrets
  are encrypted with AES-256-GCM and bound to their account ID. Accepted TOTP
  steps are consumed conditionally in the same transaction as session issuance
  and login audit, preventing concurrent replay of the same code.

Guarded endpoints under `/api/platform`:

| Method | Path | Access |
| --- | --- | --- |
| POST | /login | Password + six-digit authenticator code; rate limited |
| GET | /me | Active platform session; minimal account profile |
| GET, POST | /tenant-applications | Super Admin only |
| POST | /tenant-applications/:id/review | Different Super Admin from requester |
| GET | /audit-events | IT technical audit; Super Admin office-event allowlist only |
| GET | /health | IT/Security only; real database and Redis checks |
| POST | /logout | Revoke current session |
| POST | /logout-all | Revoke all sessions of the signed-in operator |
| GET | /sessions | Paginated active sessions of the signed-in operator only |
| POST | /sessions/:id/revoke | Revoke an owned session with transactional audit |

Routes fail closed with 503 when `PLATFORM_JWT_SECRET` is empty, shorter than
32 characters, or reused from either school JWT secret. Protected requests
require a Bearer header; cookies and query-string tokens are not accepted.
Responses are marked `Cache-Control: no-store`. No public platform registration
route exists. Keep platform keys empty until migrations and authentication are
tested in staging; do not insert sessions manually to bypass MFA.

### Company Account Directory

Super Admin can open Governance overview (`GET /api/platform/overview`) to read
application counts by status, requests awaiting that administrator's independent
review (excluding their own), and company account counts by role/status. These
are platform aggregates only, not school records or activated-tenant counts.
IT Security cannot access this endpoint. A failed refresh clears the displayed
snapshot. The `onboarding` summary separately counts approved applications with
no linked school (`awaitingSetup`) and approved applications linked to a school
marked PENDING_ACTIVATION (`pendingActivation`). These counts are not activation
readiness checks and do not imply invitation delivery or administrator acceptance.
**View approved onboarding** opens the approved application list at page one,
clearing the previous application scope. A count-query failure rejects the whole
snapshot rather than presenting invented zeros. Counts are timestamped, not live.

Review pending applications opens the application list with `scope=reviewable`
and `status=REQUESTED`. The backend derives the reviewer from the authenticated
platform account and excludes their own requests. `scope=mine` selects that
account's requests; omitting scope lists all applications. Exact status filters
accept REQUESTED, APPROVED or REJECTED. Combining reviewable with a completed
status is rejected. Filters reset pagination and do not change approval rules
or grant IT access to school onboarding contacts.

Application details in the console expose the request ID, requester account ID,
reviewer account ID and UTC timestamps already returned by the application API.
Decision reasons remain visible. Approved requests explicitly indicate that
provisioning has not occurred; rejected requests are closed, not deleted schools.
Confirmation shows the nominated admin email and requested code, and warns that
the decision cannot be edited. This adds no permission or database mutation.
After a successful create/review response the UI confirms the saved outcome
separately from list refresh. Refresh failures must not imply the decision failed.
If the write response is unavailable, the UI reports uncertainty and instructs
the operator to refresh before retrying; it never automatically repeats a write.
Old application cards and overview counts are cleared when submitting a change.
IT disable/restore actions also distinguish a confirmed save from a subsequent
list refresh failure. Unknown write outcomes clear actionable stale cards and
direct the reviewer to refresh Company accounts and inspect Access history.
Refresh performs reads only, never an automatic retry of the access mutation.
Main application, audit, company-account and session lists clear their previous
snapshot when a read starts. A failed read shows an error, not stale records or
the successful-empty message. An explicit successful retry can show an empty
list; duplicate refresh clicks during loading do not issue additional requests.
Restoration does not change the password; it requires a fresh password/MFA login.
Platform confirmation dialogs are bound to the local authenticated session
generation that opened them. Expiry dismisses those dialogs and removes loaded
records. A confirmation from an earlier session cannot submit after re-login,
even to the same account. This complements, not replaces, backend token/session
checks; already submitted requests may still finish.

`GET /api/platform/accounts` is a Super Admin-only directory of
platform identities, with bounded `page` and `pageSize`. The Company accounts
API also accepts exact `role` (SUPER_ADMIN/IT_SECURITY) and `status`
(ACTIVE/DISABLED) filters. Filters never grant IT directory access. The console
resets pagination when filters change and can clear both filters together.
The Company accounts
console tab shows name, email, role, status, creation time and account ID.
It does not query school users. IT Security is denied by the backend, not just
hidden navigation. Password hashes, MFA secrets, replay counters and sessions
are excluded by an explicit database projection. Unknown query fields fail
validation. No invitation, role change or deletion is enabled.

`POST /api/platform/accounts/:id/disable` allows Super Admin to disable only an
active IT_SECURITY account with a required 10-500 character reason. The console
requires confirmation. Self-disable and Super Admin targets are rejected.
Conditional status update, session revocation and audit insertion commit in one
transaction; audit failure rolls everything back. Already-disabled or concurrent
losing requests return 409 without another audit event. Authentication checks
account status, so disabled accounts cannot log in or reuse old tokens. Requests
already in flight may finish. No school users or tenant data are changed.
The reason is stored in the restricted audit record but omitted from the shared
audit API; do not enter secrets. Account status and revoked-session count are
exposed as safe metadata.

`POST /api/platform/accounts/:id/restore` requires a different active Super Admin
from the one recorded on the latest suspension, plus a 10-500 character reason.
It also requires `suspensionEventId` matching the latest suspension. The console
loads and displays that event before confirmation. If the account is restored
and suspended again while a reviewer is reading, the old approval is rejected
with 409 rather than applied to the new suspension. Reopen the review to read
the new event. A failed history fetch must not open a blind approval form.
Only disabled IT accounts with an enrolled MFA secret and a recorded suspension
are eligible. This cannot activate a newly provisioned, un-enrolled account.
The serializable transaction conditionally restores status, revokes remaining
sessions and records the suspension event reference in audit. Audit failure
rolls back restoration. Old tokens remain revoked; a fresh password/MFA login
is required. Credentials, MFA replay protection and roles are not reset.
The UI's Review restoration action explains these restrictions. It is a human
review attestation, not an automated assertion that an incident is resolved.

The Super Admin-only `GET /api/platform/accounts/:id/access-history` endpoint
returns bounded suspension/restoration history for a platform account. The
Company accounts screen pages through changes in groups of 20 with actor account
ID, UTC timestamp and the recorded reason. Older/Newer controls, retry and empty
states do not display stale records after a failed request. The dialog closes
at session expiry. Offset pagination can shift with concurrent activity; this
is not a complete history export or a fixed forensic snapshot.
Only the explicitly selected reason (at most 500 characters) and safe status/count
metadata are exposed. Arbitrary audit metadata is never returned. The regular
audit endpoint still omits reasons, including for IT Security. Reasons are
operator-entered statements, not verified incident findings.

### Approved Application Setup Preflight

`GET /api/platform/tenant-applications/:id/provisioning-preflight` is a read-only
handoff check for active IT/Security accounts only (Super Admin receives 403). Only APPROVED
applications are eligible; missing and unapproved IDs both return 404. IT does
not gain access to the application directory, applicant email, decision reasons,
or school content. The response checks a recorded independent review and whether
the requested organization code is currently unused, exposing no existing school
details. Database errors fail the request instead of reporting success.

IT uses setup checks from the approved provisioning queue; Super Admin does not
see this technical action. The result is a timestamped snapshot, not a reservation or permission
to create a school. `provisioningEnabled` remains false even when checks pass.
No organization, user, invitation or activation is written by this GET endpoint.
`alreadyProvisioned` indicates a linked school; an occupied code must not be
interpreted as permission to attach some other existing school.

### Pending School Creation

`POST /api/platform/tenant-applications/:id/provision` accepts an empty JSON object
and is restricted to IT_SECURITY. Super Admin reviews applications but cannot
execute this operation. It uses only approved application details and requires a
recorded reviewer different from the requester. No caller-selected school code,
organization ID, credentials or activation status is accepted.

Migration `202610081200_add_pending_school_provisioning` adds
`PENDING_ACTIVATION` and a unique application-to-organization link. A serializable
transaction creates the school with that explicit inactive status, records the
link and timestamp, and appends `tenant.school.provisioned`. Audit failure rolls
back all writes. The application ID provides retry identity: a repeat returns the
linked school without rewriting its status or duplicating audit. Concurrent or
code-uniqueness conflicts return 409; retry the same application after refreshing,
never adopt an existing school by matching its code. The response uses a string
organization ID and returns 201 on creation or 200 on replay.

Existing organization statuses/defaults are unchanged. The school login, refresh
and active-account checks allow only ACTIVE/TRIAL, not PENDING_ACTIVATION. No
school admin, password or invitation is created at this stage. First-admin
invitation/acceptance and guarded activation are still pending;
end-to-end automatic provisioning remains disabled in the preflight response.
Apply the migration only through a reviewed deployment; development tests use
disposable databases, not the live school database.

Verified with 27 migrations on isolated MariaDB: fresh-install and upgrade-baseline
runs each pass 11 integration tests, including concurrent provisioning, retry
identity, no admin creation, and injected audit-failure rollback. This is backend
integration coverage, not a production deployment or browser onboarding test.

IT now opens **Madrassa setup** in the platform console. Its bounded, read-only
`GET /api/platform/provisioning-queue` returns only approved application names,
codes, review dates and linked school IDs/statuses, not admin contacts or decision
reasons. Super Admin retains the review directory rather than the execution queue.
IT runs preflight then explicitly confirms **Create inactive madrassa**. Cancel
sends no write. Linked schools have no creation action. Confirmed writes and
unconfirmed network failures have different messages; after either, the operator
checks current progress or refreshes the queue rather than automatically resubmitting. Session-bound dialogs
and callback checks prevent stale confirmations after logout/relogin. School
creation remains separate from first-admin invitation and activation.

Blocked setup guidance distinguishes responsibilities: a failed independent
approval check asks an independent Super Admin to review the office approval;
a school-code conflict asks IT to investigate application history without deleting
an existing school or creating a duplicate. If both fail, both responsibilities
are shown. Missing or inconclusive check details remain an IT verification task,
not a blanket escalation to Super Admin. This changes guidance only: failed
preflight still offers no creation confirmation and sends no creation request.

After creation, replay, rejection or an uncertain write result, the setup panel
retains the selected application's identity and offers **Check current progress**
and **View application history**. An already-provisioned preflight offers the
same read-only follow-up. Failed progress reads remain retryable without a new
creation request; private error details are not displayed. **Back to queue**
reloads the current page with its existing search/setup filters and removes the
old follow-up state. Creation must go through fresh preflight and confirmation
again; none of these follow-up links sends an invitation or activates a school.

The queue accepts optional `q` (trimmed, at most 100 characters) to search school
name or code only. Approval and IT permission filters always apply, and SQL LIKE
wildcards are treated as literal text. The UI submits search explicitly, resets
to page one for a new query, retains the applied query during refresh/pagination,
and offers **Clear search**. Empty results do not reveal unapproved applications
or nominated administrator emails.

The optional `setup=pending|created` filter separates approved applications with
no linked school from those already linked to a school. **All approved** removes
this filter; **Awaiting setup** and **Created madrassas** reset pagination to page
one and retain the applied search. Refresh retains both filters, while **Clear
search** clears only the text query. Created is not the same as active: each row
still shows its actual school status, and linked schools cannot be created again.

### First Admin Invitation Foundation

Migration `202610081300_add_school_admin_invitations` and internal lifecycle
functions in `platform.school-invitation.ts` support one current invitation per
approved, provisioned inactive school. Only active IT may issue it; the email
comes from the approved application, not caller input. The token contains 32
cryptographically random bytes, expires after 24 hours, and is persisted only as
a SHA-256 hash. Reissuing replaces the token and invalidates the earlier one.
Issuance and a token-free platform audit event commit together.

Acceptance requires the token, full name and a password of at least 12 characters
and at most 72 UTF-8 bytes. Serializable acceptance creates exactly one DISABLED
school ADMIN with a bcrypt hash and stores an acceptance timestamp/user receipt
atomically. Expired, consumed or replaced tokens cannot be used. The email,
organization, role and status cannot be supplied by the accepting client.
The school stays PENDING_ACTIVATION; no access/refresh token is issued. Activation
is a separate internal review workflow described below. Acceptance is attributed through its
invitation receipt, not falsely logged as an action performed by the issuing IT.

No email delivery service is connected. The acceptance HTTP boundary described
below is wired but disabled; there is still no acceptance UI or issuing endpoint.
The plaintext token return is for a future trusted delivery adapter
only: never return it to IT, put it in audit/logs, or add a public route without
delivery, rate limiting, safe link handling and review. No real invitation has
been sent. Tested on isolated MariaDB with 28 migrations: expiry, rotation,
concurrent acceptance, password hashing and rollback on issuance/acceptance
failure. Public invitation acceptance and browser end-to-end tests remain pending.

### Invitation Acceptance Boundary

`POST /api/school-invitations/accept` is mounted **disabled by default** and
returns 503 without calling the database or rate limiter. The current composition
root supplies no enabling options. The company has confirmed that it does not yet
have an email delivery service; do not enable acceptance or expose issue tokens as
a substitute. No SMTP/API credentials or provider have been assumed or added.

The router factory can be enabled explicitly in isolated tests with a mandatory
limiter. It consumes limits before validation/database work: 10 attempts per token
and 30 per IP per 15 minutes, counted atomically in Redis. Keys contain HMACs, not
raw tokens or IPs; weak/missing secrets, Redis failures and invalid limiter replies
fail closed. Redis connect/command timeouts are bounded. A 429 includes
Retry-After: 900. Configure trusted proxy handling deliberately before deployment;
never trust arbitrary client-supplied forwarding headers for rate-limit identity.

Acceptance takes token, fullName and password in a POST body, never a URL query
or path. Future browser invitation links must keep the token out of server access
logs (for example a fragment handled by the client). Responses are no-store and
no-referrer, validation/database errors are sanitized, and success returns only
PENDING_ACTIVATION with no identity, cookie or access/refresh tokens. Database
errors containing invitation secrets are not passed to the generic error logger.
Email delivery and browser end-to-end testing remain pending. The frontend now
has a testing-stage acceptance page at `/school-invitation`, separate from school
and platform session screens. It accepts a manually entered invitation code in
the form, never parses one from URL queries, and submits only token/fullName/
password in the POST body with no bearer authorization added. No credential is
persisted by this page. Passwords are cleared after each completed attempt and
all fields are cleared on confirmed acceptance. Success displays waiting for
activation; it never signs the user in. Duplicate clicks are blocked while a
request is pending, and requests have a 25-second timeout with no automatic retry.
The deployment-disabled notice remains visible and the API still returns 503:
the page does not enable acceptance or send invitations. Widget/client tests use
mock responses at mobile and desktop widths, not a live invitation workflow.

### Activation Review Foundation

`activateSchool` in `platform.activation.ts` is internal only; there is no public
or platform HTTP activation endpoint yet. It requires an active Super Admin
other than the original requester, independent application approval, a linked
PENDING_ACTIVATION school with a recorded provisioning timestamp, and the exact accepted invitation receipt. The accepted
user must belong to that school, match the nominated email and have ADMIN role.
The caller cannot choose a school/user ID to activate.

Technical review is a separate internal `recordTechnicalReview` service, available
only to active IT_SECURITY accounts. It requires all five attestations (tenant
isolation, access controls, audit trail, backup/recovery and support escalation)
plus a private evidence reference. These are human attestations, not automated
proof. They must represent actual review, and the reference must never contain
secrets. The service records `tenant.technical-review.recorded` without changing
school or administrator access. Super Admin cannot submit this review.

The immutable audit receipt binds the sign-off to the exact reviewed application,
school, invitation and accepted administrator state using a SHA-256 fingerprint.
It is valid for less than 24 hours (an internal freshness policy), and the IT signer
must still be active with IT_SECURITY role at activation. Missing, stale, future,
foreign-application or mismatched-state receipts fail closed before access changes.
Only the latest IT receipt for that application (ordered by creation time, then
event ID) can authorize a first activation. A submitted older receipt is rejected
even if it has not expired; this matches the onboarding status view and prevents
bypassing a newer review. Recorded activation replays still perform no writes.
Office activation input is now only `invitationId`, `technicalReviewId` and
`approvalReason`; technical checklist/evidence fields are rejected. IT cannot
provide the final office approval. No sign-off or activation HTTP route is exposed.

`withdrawTechnicalReview` is also internal-only and requires an active IT account,
the latest review ID and a reason (10-500 characters). Any authorized IT operator
may withdraw the latest sign-off before activation, including another operator's
review. The immutable `tenant.technical-review.withdrawn` event is linked directly
to that `TechnicalReview` ID; it does not delete evidence or change school/admin
access. Repeating the same withdrawal returns `withdrawn: false` without another
audit write. Stale review IDs, non-pending schools and previously activated schools
are rejected. Serialization conflicts require an explicit refresh/review, not an
automatic write retry. This is not a school suspension or incident response API.

Activation and onboarding check for that withdrawal independently of timestamp
ordering. The withdrawn receipt cannot authorize activation again. A new IT
review is required; its separate receipt is unaffected by the previous withdrawal.
Super Admin sees only that preparation is waiting on IT. The withdrawal reason
and evidence remain outside office history and the progress response.

A serializable transaction changes only the pending school and accepted disabled
admin to ACTIVE, then records `tenant.school.activated` with the IT receipt ID and
office approval reason, not a copied technical checklist.
An audit failure rolls back both changes. A completed, audited activation can be
replayed without duplicate audit or writes only while both school and admin
remain ACTIVE. An existing activation audit with inconsistent current access
requires review, including a school incorrectly returned to PENDING_ACTIVATION.
A suspended school or subsequently
disabled administrator cannot be re-enabled through onboarding replay. This is
not a general school-unsuspension or account-restoration tool. No login tokens are
issued by activation. Delivery, public acceptance, activation review UI and
end-to-end browser verification remain required before deployment.

### Onboarding Progress View

Super Admin's approved application cards and the IT setup queue offer read-only
**Onboarding progress**. The protected
`GET /api/platform/tenant-applications/:id/onboarding-progress` checks current
approval, linked school, invitation receipt, first-admin state and activation
audit. It reports provisioning pending, invitation pending/expired, acceptance
pending, activation review pending, active, or review required. Missing and
unapproved records return the same 404. Both company roles may read approved
handoffs; school roles cannot access them.

The response contains milestones and UTC timestamps, never invitation tokens,
hashes, nominated email, passwords or school content. "Invitation record created"
does not claim email was sent; delivery remains unconfigured. An ACTIVE school is
shown as fully active only with matching accepted active ADMIN and an activation
audit. Suspension, a subsequently disabled first admin, mismatched acceptance or
missing approval/provisioning evidence requires review instead. Historic completed
milestones do not override the current status. Dialogs remain session-bound and
no progress-view action writes or activates anything.

Both company views offer **Refresh progress** without reopening the view. Refresh
hides the previous snapshot immediately and blocks duplicate requests while
loading. A failed refresh shows a retry message rather than stale readiness;
responses arriving after session change or after closing the view are ignored.
The open view checks snapshot age locally every 15 seconds. Once `checkedAt`
is at least one minute old, missing, invalid or in the future, progress and
readiness claims are hidden until a successful refresh returns a current check
time. This timer makes no network requests or writes and is disposed with the
view. It is a freshness warning, not a replacement for server-side authorization
or activation checks; clock skew can also require a refreshed, verified time.

For IT only, the same response includes `activationReview`: seven
read-only prerequisite checks and five outstanding manual evidence reviews.
The current requester cannot pass readiness even when another reviewer approved
the application. Missing provisioning evidence, unmatched acceptance, changed
access or a previous activation prevents readiness. Super Admin responses omit this
section entirely. `activationEnabled` remains false, including when recorded
prerequisites pass; this is not an activation authorization or a substitute for
operator evidence. No activation POST endpoint has been added.

When acceptance is complete and activation review is pending, the snapshot now
includes `nextResponsibility`: `IT_REVIEW` until a current matching IT receipt
exists, then `OFFICE_APPROVAL`. The latest receipt is checked against the exact
onboarding fingerprint, its 24-hour lifetime and the signer's current active IT
role. Super Admin receives only that next-step summary, not receipt details or
technical failure reasons. IT's `activationReview.signOffStatus` distinguishes
`MISSING`, `CURRENT`, `WITHDRAWN`, `EXPIRED`, `STATE_CHANGED`, `OPERATOR_UNAVAILABLE` and
`NOT_READY`. Fingerprints, evidence references and signer identity are never
returned. These are point-in-time read-only indicators; activation rechecks its
own authorization and receipt independently. A current IT review is not an
automated security certification or an enabled activation action.

The progress panel labels **Responsible next** for every stage. IT owns inactive
school setup, invitation preparation, technical preparation and investigation;
an independent office approver owns final business approval, never the original
requester. After activation, the madrassa administrator owns daily school work.
While email delivery is unconfigured (the current backend default), invitation
stages explicitly remain with IT and show a delivery-setup warning rather than
implying the administrator received an email. A configured delivery flag is not
proof of actual delivery. Unknown stages direct users to IT, with no repair or
activation controls. This guidance is read-only and reveals no technical evidence
to office users.

### Self-Service Session Controls

The IT console's My sessions view shows current/other active sessions, session ID,
sign-in time and expiry (UTC). API listings are bounded and filter by the
authenticated account, current role, unrevoked state, expiry and recent MFA.
No client-selected account ID is accepted. No tokens, MFA secrets, IP addresses
or guessed device/location labels are exposed. This is not a device inventory.

Revocation requires UI confirmation and server-side ownership checking even for
Super Admin. Missing and foreign session IDs both return 404. An owned session
already revoked returns zero changes without a duplicate audit event. Revocation
and its audit commit together; an audit failure fails the transaction. Revoking
the current session returns the console to sign-in after server confirmation.
Requests already in flight may finish. Existing logout/logout-all remain available.

The sign-out-all menu requires explicit confirmation explaining that only the
current company account's platform sessions are affected, including this session.
School accounts and other company accounts are unaffected. Cancel sends no write.
The confirmation is bound to the session that opened it: expiry dismisses it,
and logging in again invalidates it even for the same account. Ordinary single
session sign-out remains a direct action.

The console's sign-out menu clears local credentials and loaded governance data
after the revocation attempt, including network errors or server failures. Requests
have a 25-second timeout. If server revocation is not confirmed, the sign-in screen
explicitly says only local sign-out is complete and directs the operator to sign
in again and review My sessions. It does not claim other sessions were revoked,
retry the write automatically, or revoke a newer login that replaced the session
while the request was pending. Other server sessions can remain active until
revoked or expired. Late responses from an older session cannot return protected
data or clear the newer session; responses arriving after local expiry are rejected.

### Audit Filters and Details

Super Admin has no technical-audit permission. Its requests to this endpoint
always use an office-event allowlist: application requests/approvals/rejections,
school activation and company-account disable/restore decisions. Technical action,
actor ID or actor-role filters return 403 before reading events. Unknown future
events are excluded by default. The office UI hides health, sessions diagnostics,
technical setup, actor investigation and technical readiness checklists. Normal
sign-in, MFA and self sign-out remain available; these are account protection,
not access to IT operations. IT retains technical audit/health/setup permissions,
but does not gain office approvals or company-account administration.

The audit endpoint accepts bounded `page`/`pageSize`, exact `action`, `actorRole`
(SUPER_ADMIN or IT_SECURITY), exact `actorId`, and inclusive UTC ISO `from`/`to`
timestamps. Invalid/reversed ranges and unknown query parameters return 422.
Optional `applicationId` restricts results to that exact application's events
(including linked TechnicalReview withdrawals for IT only), without requiring or
exposing its school contents or nominated admin contacts.
Missing application IDs return an empty event list, not an application lookup.
Ordering remains newest first, with event ID as the tie-breaker. These filters
never grant tenant-data access or enable free-text searches of sensitive payloads.

The console offers event, role and time-period filters, resets pagination when
filters change, and expands event/account/entity identifiers for investigation.
**View application history** opens a scoped audit from a Super Admin application
card or a TenantApplication audit event visible to either company role. The
scope remains active when event/role/period filters change; **Show all application
and platform events** clears the scope and filters. New event options include
inactive school creation, invitation recording and school activation. Invitation
recording is not proof of email delivery. Opening history is read-only.
The onboarding dialog also offers **View office history** to Super Admin (only
office-allowed events) and **View application history** to IT. IT can open that
same scope directly from a setup-queue card or its progress panel. Navigation
closes the dialog, verifies the original session is still current, clears prior
audit scopes/filters and opens page one for the selected application. Refresh
retains this scope. It sends only audit reads, never provisioning, invitation or
activation writes, and does not expand either role's permissions.
IT's Event filter also includes **IT sign-off recorded** and **IT sign-off
withdrawn**, using exact technical-review actions. Office history does not offer
these options, and the backend rejects either action for Super Admin. Sign-off
evidence, fingerprints and withdrawal reasons are not included in this audit
listing. Withdrawal events reference a TechnicalReview receipt. IT's application
history also includes withdrawals whose internal metadata links exactly to that
application, so both recorded and withdrawn sign-offs can be traced in one scope.
Action, actor and time filters still apply to both kinds of event, before bounded
pagination. Office history continues to use only its office-event allowlist and
does not include TechnicalReview events or withdrawal reasons.
IT can choose **View sign-off history** on a recorded review or its withdrawal.
The exact `technicalReviewId` audit filter includes only the original recorded
review (by event ID) and withdrawals referencing that receipt. It combines with
application/action/actor/time filters rather than replacing them. Missing IDs
return an empty list. Super Admin receives 403 for this filter. Opening the view
clears prior scopes and resets pagination; Refresh retains the review scope and
Show all clears it. No private evidence, reasons or new write action is exposed.
**View actor activity** on an event opens an exact `actorId` scope for IT only,
clears the application/action/role/period filters and resets page
one. Refresh and subsequent filters retain this scope; opening application
history or clearing all events removes it. Events without an actor ID do not
offer this action. The scope follows the recorded actor, not the affected entity,
and the UI explicitly warns that failed-login IDs are targets, not verified people.
A failed-login event's account ID identifies the target, not a verified attacker.
This is not a complete threat feed: unknown-account and throttled requests do
not currently create platform audit rows.

API responses now allowlist only approved status/previousStatus values and
nonnegative integer counts from metadata. Other fields, including unexpected
future nested payloads, are removed before either platform role receives them.
This does not delete or rewrite stored audit records. There is no audit-edit or
audit-delete API. Offset pagination can shift during concurrent writes; this
view is not a forensic snapshot/export.

### Platform Operational Health Checks

`GET /api/platform/health` requires a live platform session and the health-read
permission. It performs database `SELECT 1` and Redis `PING`, returning only
overall healthy/degraded status, UTC check time, per-service availability and
successful-probe latency. Raw exceptions, URLs, credentials, versions and school
data are not returned. A completed degraded snapshot uses HTTP 200 with
`data.status=degraded`; authentication or infrastructure errors can still prevent
the endpoint from returning any snapshot.

Probes have a three-second response deadline, short database transaction/Redis
timeouts, single-flight request sharing and a five-second process-local cache.
The response deadline is not general-purpose cancellation of an underlying
database connection attempt. There is no background polling or persistent health
history. UI Refresh clears the prior snapshot before a new request so failures
cannot leave an old green result displayed as current.
The health panel also reevaluates snapshot age locally every 15 seconds. At
60 seconds old, its heading requires refresh rather than claiming current
availability. Missing, invalid or future check timestamps show an unverified-time
warning (including possible device clock skew). A fresh successful response
restores the normal heading. This is a UI freshness threshold, not an SLA or a
background health probe; it sends no network requests and stops on disposal.

Unavailable services show contextual, read-only operator guidance: database
connectivity checks and verification of uncertain writes, or Redis connectivity
checks without bypassing login protections. Operators are directed to record
the check time/service in their approved incident channel without credentials
or school records, escalate and explicitly refresh to verify recovery. Guidance
is hidden when no failed service is reported or the snapshot is cleared. This
does not create incidents, restart infrastructure or add operational permissions.

This is an operator connectivity view, not a public readiness probe, uptime SLA,
threat detector or backup verifier. Authentication itself needs the database;
if authentication, the database or the API is down, use independent infrastructure
monitoring. Health reads do not write an audit row on every refresh. No platform
permissions or tenant-data access have been expanded by these probes.

### Login and Controlled Bootstrap

For a disposable, local-only company and family demonstration, run from `backend`:

```bash
npm run platform:demo -- --start
```

This creates a new private `/tmp/afaq-local-demo-*` MariaDB data directory and
Redis instance on loopback ports, installs the schema there, and binds a
full application API to `127.0.0.1:4087`. It does not use the configured school
database or import its records. Two Super Admins, one IT account, one school
admin and one parent account get random
passwords; credentials are written to the printed private JSON
file (mode 600 in a mode-700 directory), never to project files. The same five
login passwords are retained between runs in `~/.afaq/platform-demo/credentials.json`
(directory mode 700, file mode 600); the disposable database itself is still
recreated each time. On first use after this change, the script imports the
most recent valid credentials file from `/tmp/afaq-local-demo-*` if available.
Use `jq -r '.[] | [.role, .email, .password] | @tsv' ~/.afaq/platform-demo/credentials.json`
to read the saved logins. Add `--rotate-demo-passwords` after `--start` only when
you intentionally want to replace them. These seeded identities are demo fixtures,
not production bootstrap or an IT invitation flow.
The parent has two linked demo children, with no fabricated academic results.
Use the school admin's Family accounts page to issue its family number. The
parent can then use that number with its unchanged password. Child admission
numbers remain separate. New starts do not preserve issued family numbers.
The API runs in a separate process with explicit disposable database/Redis URLs,
fresh signing secrets, dotenv disabled, and payment-provider mock mode enabled.

Build Flutter web with `--dart-define=API_BASE_URL=http://127.0.0.1:4087` and serve
it at `http://127.0.0.1:8087`; open `/#/login`. Development loopback browser origins
are allowed by the normal app policy; browser auth still requires Origin and
X-MIF-Browser headers. School accounts use their usual sign-in. The demo seeds
platform accounts without authenticators: sign in with email and password in
the local demo. To test the production MFA flow, enrol the demo accounts and
run the server under the production policy with the required keys. Recreating
the database removes enrolments.
An optional
`--reuse-demo-passwords /tmp/afaq-local-demo-REPLACE/credentials.json` after
`--start` imports passwords from a specific previous local demo when creating
fresh demo accounts; it does not copy school records or modify the previous database.
The normal login rate limits and role authorization remain active. Never
publish this file or reuse these credentials outside the demo. Ctrl+C stops
the demo API and its services; temporary data remains private until removed or
the OS cleans `/tmp`. Each new start creates new accounts and a new directory,
not a resume or password reset. It refuses `NODE_ENV=production` and requires
explicit `--start`; no existing database is migrated or overwritten.

To refresh a running disposable demo API without reseeding its database (Linux):

```bash
node scripts/reload-local-demo-api.mjs <api-pid> <demo-supervisor-pid>
```

Use the Node processes running `scripts/local-demo-api.ts` and
`scripts/platform-local-demo.ts`, not the npm wrapper PIDs. The helper verifies
workspace paths, ancestry and disposable loopback database/Redis configuration
before stopping only the API. It retains the environment in memory, including
existing signing keys; it does not print secrets, run migrations or reseed.
The replacement watches backend source changes and stops when the original demo
supervisor exits. Keep the helper terminal open. Existing credentials and family
numbers remain unchanged. This is a local development handover, not a production
deployment command; schema changes still require a separately reviewed migration.

If the demo supervisor/API/Redis have stopped but its isolated MariaDB process
is still alive, recover without recreating accounts or migrating the database:

```bash
node scripts/resume-local-demo-api.mjs <surviving-demo-mariadbd-pid>
```

The helper validates the private `/tmp/afaq-local-demo-*` data directory and
nonstandard loopback ports, reads the original configuration from that process
without printing secrets, and starts only Redis and the API. Ports must be free.
Passwords, records and signing keys are retained; Redis ephemeral state is not.
Keep this command running. Ctrl+C stops only the services it started, not MariaDB.
It cannot recover a stopped database or missing original process environment.

Unified login JSON is `login`, `password` and, for platform staff, `code`; company responses include
`scope: platform`, a 15-minute access token and minimal profile, not a refresh
token. School browser responses retain their existing HttpOnly cookie flow.
The compatibility platform endpoint requires `email`, `password` and `code`.
Neither endpoint accepts client-selected roles.
Production requires HTTPS at the trusted ingress. Registration-number issuance
and parent/child selection are a subsequent feature, not implemented by this login change.

Both platform entry points require the same verified TOTP before issuing any session.

TOTP uses SHA-1 and 30-second time steps, allowing one adjacent step for clock
drift. The implementation is checked against the SHA-1 vectors in
[RFC 6238 Appendix B](https://www.rfc-editor.org/rfc/rfc6238#appendix-B), including
times beyond 2038. Keep server clocks synchronized. These tests do not replace
a security review before production deployment.

Redis limits all attempts, including successful ones, to 10 per normalized
email and 30 per source IP per 15-minute window. Limit keys use HMAC rather than
plaintext email/IP. Redis failure blocks login with 503; exhausted limits return
429 and Retry-After. Do not reset the account limit on success. Configure trusted
proxy handling deliberately before deployment; never trust arbitrary forwarded
IP headers. Deployments sharing Redis must use the same platform keys and clocks.

For platform login and enrollment, `PLATFORM_MFA_ENCRYPTION_KEY` must be an independent random 32-byte key encoded
as 64 hex characters, distinct from all JWT secrets. Back it up securely outside
the repository: losing it prevents MFA login. Key rotation requires re-encrypting
existing secrets; do not simply replace the key. No automated MFA recovery,
password reset, key rotation or IT-account invitation exists in this phase.

After backup, staging migration tests and secure key configuration, an authorized
host operator can run the following in a private, non-recorded interactive terminal:

```bash
ALLOW_PLATFORM_BOOTSTRAP=true npm run platform:bootstrap
```

The command requires distinct keys and prompts for CREATE or ENROLL. It verifies
the password and possession of the authenticator seed before committing. Use
Platform staff sign-in with email, password and a fresh code. Repeat for a
second trusted reviewer, then remove the bootstrap environment flag.
There are no default passwords and no credentials are written to project files.

Bootstrap creates at most two SUPER_ADMIN accounts, counts disabled reviewers
toward that limit, refuses duplicate email rather than overwriting credentials,
and uses a serializable transaction to serialize competing setup attempts.
The CLI is a privileged host operation, not a remotely accessible API. An
unsuccessful setup must discard its displayed key before retrying. School user
tables are never modified. Staging must verify the limit under real MySQL
concurrency; the automated tests below use mocks.

The service accepts only a verified platform context, never school `authUser`.
Application approval is deliberately NOT school activation: it creates no
Organization, branch, user, invitation or enrollment. Rejected application codes
remain reserved in this first phase; reopening/releasing them needs an explicit
audited workflow. Code availability is rechecked at review and must be checked
again during future provisioning.

Audit records store actor, action, entity and status changes, not passwords,
tokens, school content or administrator email. No update/delete audit method is
exposed; database administrator tamper protection and external archival remain
deployment work. Account status/permissions are checked on every service call.

Validation from backend/:

```bash
npm run prisma:generate
npm run typecheck
npx vitest run tests/platform-governance.test.ts tests/platform-routes.test.ts tests/platform-login.test.ts tests/platform-login-limit.test.ts tests/platform-health.test.ts tests/platform-audit.test.ts tests/platform-sessions.test.ts
```

Tests use an isolated mocked Prisma client, not the school database. They verify
permission boundaries, token/session validation, logout, HTTP cross-domain
rejection, decision guards, audit-write failure propagation and compare-and-set
conflicts, RFC TOTP vectors, encrypted-secret tamper rejection, login replay
guards, bootstrap limits and limiter failure handling. HTTP tests require
permission to open an ephemeral local port.
An isolated real MariaDB/Redis upgrade test is now available. None of the
platform migrations has been applied to the running school database.

### Disposable Database Verification

Prerequisites: local `mariadbd`, `mariadb-install-db`, `mariadb`, `redis-server`
and `redis-cli`, plus installed backend dependencies and generated Prisma client.
The runner creates a private temporary data directory, dynamically allocated
loopback ports, a random database name and test secrets. It does not read an
existing database URL for its test connection or modify running school services.
Private-socket shutdown and temporary-directory cleanup run on normal completion
or caught errors. Do not run the underlying integration test against live data.

```bash
# Full historical migration replay (currently fails: see blocker below)
npm run test:platform:staging

# Test an existing-schema upgrade with the three governance migrations
npm run test:platform:staging -- --upgrade-baseline

# Test the safe empty-database installer and the complete migration history
npm run test:platform:staging -- --fresh-install
```

The upgrade mode derives a pre-platform baseline from the current Prisma schema
by removing only the platform models/enums. It creates that baseline in a fresh
disposable database, then applies the five actual governance/onboarding SQL migrations.
This is NOT a replay of historical migrations or a copy of production data.

Verified result: 15 real-service integration tests pass, covering concurrent
bootstrap limits, login/replay rejection, independent approval, audit/revocation,
concurrent decision exclusivity, live database/Redis health checks, Redis throttling and database rollback when an
injected audit trigger rejects a write. Both request creation and OTP/session
creation roll back on audit failure. Test-only OTP watermark resets avoid waiting
for an authenticator period; they are never used in application code.

The HTTP onboarding journey creates disposable requester, reviewer and IT
fixtures, then signs each in through the actual password/MFA login route. It
checks requester self-approval rejection, approved-only IT visibility, separation
of approval and provisioning, inactive creation/retry, sanitized read-only
progress, role-specific readiness, and logout token invalidation. These requests
use real MariaDB and Redis rather than mocks. No school admin or invitation is
created by provisioning, and the public acceptance route remains disabled.
This is HTTP-to-database coverage, not browser-to-backend end-to-end verification.

**Historical-order limitation:** direct full historical replay still fails at
`202605071410_add_parent_portal_tables` with MariaDB foreign-key error 1005/150.
That migration references tables created by later migrations. This predates the
governance changes. Do not rename already-applied migrations, disable foreign-key
checks, or mark a failed migration as applied on a live database as a shortcut.
The guarded fresh installer below provides a tested installation path without
rewriting that history. It does not fix shadow-database replay by `migrate dev`;
a separate reviewed rebaselining plan is still needed for that workflow.

### Safe Fresh Installation

For a new, already-created, empty database only, set `FRESH_DATABASE_URL` in the
operator's secure environment and run:

```bash
npm run db:install:fresh -- --confirm-empty-database
```

Do not put credentials in shell arguments/history or use the school database as
the target. `DATABASE_URL` is deliberately NOT a fallback. The installer checks
for any existing tables/views or stored routines and refuses a non-empty target,
including a database with failed or partially applied migrations. It performs
no reset, DROP, automatic retry, foreign-key disabling or deletion of school data.
An advisory database lock prevents two instances of this installer running
against the same target at once. Use a maintenance window and prevent other
writers; this lock cannot control unrelated SQL clients.

It executes the unchanged tenant/auth and student-domain SQL first, recording
each prerequisite with Prisma only after that SQL succeeds. It then runs normal
`migrate deploy` for the remaining migrations, including parent portal and platform
governance. All original file names, contents and checksums are preserved. This
is not a blanket `resolve --applied` shortcut for migrations that did not run.

Verified on disposable MariaDB: 28 migrations up to date, subsequent normal
`migrate deploy` reports no pending migrations, a repeat fresh installation is
refused, and all 15 real-service governance tests pass. The same 15 tests also
pass after upgrading a schema-derived pre-platform baseline (not a replay of
historical migrations). Activation regressions cover missing provisioning
timestamps, concurrent activation, audit-failure rollback and inconsistent
post-activation access, verifying blocked attempts do not change access or add
activation audit records. The runner additionally
checks that missing confirmation or missing explicit target is rejected.

MySQL DDL does not roll back as a unit. If installation fails halfway, stop and
inspect the new target; do not rerun with an override or mark failed SQL as
applied. The installer has intentionally no force/recovery option. Existing
deployments continue using their normal reviewed upgrade process, not this tool.
The live school database has not been migrated or modified during these tests.

The runner's tests are skipped by ordinary `npm test` unless the isolated-run
flag and an explicitly named disposable database are supplied. Existing tests
elsewhere may use school data; this runner executes only its dedicated test file.
Browser-to-backend staging smoke tests and recovery/key-rotation operations remain
pending. The frontend UI tests still use mocked responses.

### Platform Web UI Regression Checks

From the repository root, run `bash scripts/test-platform-web.sh`. Set
`FLUTTER_BIN` if Flutter is not on PATH and `CHROME_EXECUTABLE` if Chrome or
Chromium cannot be discovered automatically. Existing Flutter dependencies must
already be installed; the runner uses `--no-pub`.

Verified: 80 tests pass in headless Chromium, including shared password-only login,
opening Super Admin onboarding readiness, failed refresh hiding stale results,
successful retry, IT queue search/setup filters/pagination, provisioning/progress
views, application/actor-scoped audit navigation, onboarding overview navigation,
main-list refresh failure/retry handling, service-specific health guidance,
snapshot expiry, unverified check timestamps and office/IT next-step guidance,
and session-bound dialogs.
Role-boundary regression checks additionally cover office-only history, hidden
technical navigation and omitted IT readiness for Super Admin. Backend checks
cover direct technical endpoint/filter denial and the office allowlist. Both
isolated fresh-install and upgrade-baseline suites pass; the upgrade HTTP journey
also verifies real database office history excludes provisioning events visible
to IT. The internal activation service is still not exposed as an operator action;
independent IT sign-off and office activation approval are enforced internally.
Delivery, operator-facing review screens and reviewed rollout remain prerequisites
before exposing that workflow.
The sign-in/onboarding flow is checked at 390px and 1280px widths. These are
browser-executed Flutter tests with mocked HTTP responses, not proof of live
MFA, delivery or browser-to-backend integration. They do not modify school data
or activate real accounts.

CI runs this browser suite after the standard Flutter tests. A separate
`platform-staging` matrix runs both fresh installation and schema-baseline
upgrade checks using disposable MariaDB and Redis, without deployment secrets.
The main backend CI job initializes its empty service database using the guarded
fresh installer rather than replaying migrations in the known-invalid historical
order. These workflow changes still require an actual GitHub Actions run to
verify the hosted runner environment.

For a local release gate with browser checks, set `RUN_PLATFORM_WEB=1` when
running `bash scripts/release-gate.sh`. This opt-in requires an installed browser;
it does not enable live API smoke tests or deploy anything. The release gate's
existing backend tests still need their normal test environment.

Next implementation gates, in order:

1. Use the tested guarded installer for new empty databases. Historical-order
   shadow-database replay remains a separate rebaselining task.
   Real-service governance fresh-install/upgrade/concurrency/rollback tests pass; complete
   browser staging smoke tests, recovery and key-rotation procedures before
   reviewed deployment with dedicated secrets.
2. End-to-end platform console and staging integration tests for the guarded routes. The
   isolated HTTP tests already check cross-domain token rejection; full database
   and browser-session coverage remain necessary before release.
3. IT provisioning of approved applications only, expiring first-admin invite,
   transactional activation and retry/idempotency handling. No school access
   before acceptance and activation checks.
4. Extend the implemented operational health/audit views with incident workflow,
   backup verification and approved, time-limited support access. No routine
   access to school content for IT.

Before deployment, back up and test migration on a disposable/staging database.
Do not manually activate platform accounts or expose the internal service as an
unauthenticated route to bypass these gates.
# Family Login Foundation

The family uses one PARENT account linked to one guardian profile. Existing
student-guardian links allow that account to switch between children without
merging their academic, attendance or financial records. A family login is not
a student's admission number and is never used as the password.

After applying the additive `202610091400_family_login` migration to an explicitly
selected test database and generating Prisma Client, a school ADMIN can call:

```http
POST /api/users/:id/family-registration
Content-Type: application/json
Authorization: Bearer <school-admin-access-token>

{"regionCode":"DSM"}
```

The response includes `userId` and `familyLoginId`, for example
`DSM/FAM/26/001`. FAM denotes the family rather than a child's current course.
The server chooses the Dar es Salaam calendar year and allocates a sequence
shared across schools for each region/year. The identifier is globally unique.
Repeated requests return the existing identifier unchanged. Issuance, counter
allocation and the school audit entry share one serializable transaction.
Only active school admins can issue numbers to active parents with a guardian
profile in their school; branch-scoped admins are restricted to their branch.

The existing unified login accepts the family identifier and existing password.
Parent Home and Support pages display the account's family sign-in number with
a copy action. Unissued numbers show office guidance instead of sample data.
Both parent profile and workspace overview return only the signed-in family's
identifier; student admission numbers remain separate.
Email/phone login remains compatible during rollout. Ambiguous identities fail
with `Invalid credentials`; registration does not grant access to new children.

School admins now have a **Family accounts** workspace page for existing parent
accounts. It supports local search, guardian confirmation, region validation,
idempotent issuance, selectable numbers and clipboard copying. Disabled or
unlinked accounts cannot issue a number from the UI. Server authorization remains
authoritative. Existing passwords are never displayed or changed. Admins can
choose **Create parent account** for an existing guardian, supply an email and
initial password, then issue the family number after creation. Initial passwords
are discarded with the form; the next dialog reloads the saved family and linked
children from the server before issuance. Cancelling that dialog preserves the
account for later issuance. If reloading fails, retry only refreshes the list and
never repeats account creation. Initial passwords
must be shared privately; no email is sent. The paginated guardian picker excludes
already-linked guardians. Branch admins can only select families with children
linked exclusively within their branch; mixed-branch families require a
school-wide admin. The server rechecks those restrictions at creation and defaults
the new account to the branch admin's branch, rejecting a different requested branch.
Demo data includes Salma Demo and Yusuf Demo as a family awaiting account creation.
The family directory has mutually exclusive stages: Needs guardian, Awaiting
number, Number issued and Disabled. Counts cover the loaded authorized parent
accounts, not unregistered guardians. Search also matches linked child names and
admission numbers. Issuance updates the stage immediately and shows a confirmation
with a Show issued action; no email delivery is implied by that confirmation.

Public parent signup and office-reviewed approval are now implemented as described
below. Configured regional-code policy and automated email delivery remain separate
work. The UI requires the migrations and updated backend; it has not been enabled
on the existing school database.
No email delivery is configured. Do not apply this migration to an
existing school database without the normal backup and deployment review.

### Isolated family-account verification

From `backend/`, run:

```bash
npm run test:platform:staging -- --fresh-install --family-registration
```

This creates disposable MariaDB and Redis instances on temporary loopback ports,
installs the migration history in an empty test database, and removes the
instances afterward. It never falls back to the configured school database.
The integration suite exercises issuance and unchanged passwords, unified login,
browser cookie refresh, sibling visibility, unrelated-child denial, role/school/
branch restrictions, concurrent issuance, cross-school uniqueness, transaction
rollback on audit failure, and disabled-account denial.

Account creation also claims guardian/student links conditionally inside the
transaction. Concurrent requests cannot replace an existing parent or learner
link: the losing transaction rolls back its newly created account and returns
409. The isolated suite now includes both creation races (10 integration tests).
This protects one account per guardian record; it does not merge duplicate
guardian records.

Verified on 2026-10-09: eight disposable-database integration tests and 24
family/unified-login regression tests passed, with TypeScript checking clean.
MariaDB's changed-record error 1020 is retried as a full transaction, alongside
Prisma serialization conflicts, with a three-attempt limit. Other unknown database
errors are not retried or masked. Browser-session checks here use HTTP requests;
they are not a manual browser or physical-device UI acceptance test.

### Family self-registration and password recovery

- `/parent-access` is the public family request form. Name, email, phone, child
  references and a chosen password are submitted to `/api/auth/family-registration`.
  The server chooses the public site's active organization and main branch; no
  caller-supplied role, school, branch or student link is accepted. Multi-school
  public hosting must configure the correct `PUBLIC_SITE_ORG_CODE` per deployment.
- A pending application grants no login or child access. Only the password hash is
  stored. Duplicate emails receive the same generic response and never replace a
  pending applicant's password. Each response provides a private receipt; the
  accepted application's receipt hash is stored, never its plain receipt.
- School ADMIN opens Family accounts > Registration requests. Independent identity
  verification and the applicant's original receipt are required for approval.
  A name/admission match is not proof of guardianship. The receipt is NOT a login
  factor or a password. If it is lost or a request is disputed, do not approve it:
  the office can reject the pending request and ask the verified family to submit
  again. Resubmission issues a fresh receipt/password hash only for rejected requests.
- Approval atomically claims an available guardian in the reviewing admin's scope,
  creates an active PARENT account, issues a family number, and records an audit
  event. Concurrent approvals cannot create a second account. Rejection creates
  no account. Both decisions erase the application's stored password hash.
  Branch admins are restricted to their branch. School-wide admins may approve a
  family whose children span branches; that parent account has school-wide scope
  but still sees only its verified guardian-linked children.
- The school supplies the family number privately. The password chosen at signup
  stays unchanged. No automatic email, receipt delivery or email verification is
  implemented; never promise delivery. Pending requests require office follow-up.
  Duplicate pending requests never replace the original credentials. A new public
  submission can reopen an office-rejected request; the previous decision remains
  in the audit trail.
- School users can use Account menu > Change password. Super Admin and IT can use
  the Change password control in the company console. The current password is
  required; success revokes all sessions and requires sign-in again.
- Verified family recovery is available to school ADMIN through Reset password on
  a parent card. It cannot reset school administrators or company accounts. The
  office supplies the new password privately; the family number is unchanged.
  The public Forgot password page remains an office-help request, NOT an automatic
  email reset. Company account recovery remains with the company's authorized IT
  operating procedure; a school administrator never receives that authority.
- School access/refresh tokens carry `authVersion`. Password changes increment the
  version and revoke refresh tokens; all authenticated school requests check the
  current account/version, including branch and active-school status. Legacy tokens
  without a version represent version zero only. Company changes revoke its
  database-backed sessions independently.

### Deployment boundary

Migration `202610091600_family_applications` adds the request table and school
session version. Deploy it before running the new API. The isolated integration
command above installs all migrations and tests pending access denial, receipt
validation, approval races, scoped review, rejection, and password revocation.

The live isolated demo can be backed up and upgraded without losing its accounts:

```bash
node scripts/upgrade-local-family-demo.mjs DEMO_API_PID --confirm-isolated-demo
```

This Linux helper verifies the process, working directory and private loopback
database. It refuses port 3306 and any database except `afaq_local_demo`, makes a
private SQL backup under `/tmp`, then runs migration deploy with the demo's own
environment. Never use it for the real school database.

Before real deployment: arrange a protected database backup and tested restore,
review migrations, configure the public school mapping and trusted web origins,
schedule the API/client deployment together, and run acceptance checks with
authorized school accounts. This work does not migrate the existing `mms` database.
Replace all API workers together: old workers do not enforce the new session
version and must not continue serving traffic after password recovery is enabled.
Automatic email remains blocked on choosing/configuring an email provider and
verifying its sender domain. Do not paste SMTP passwords or API keys into chat.

## Family Email Preview (2026-10-09)

From `backend`, inspect the Afaq notification drafts without sending email or
reading account data:

```bash
npm run email:preview -- approved
npm run email:preview -- password-changed
npm run email:preview -- approved --html
npx vitest run tests/family-email.test.ts
```

The previews use synthetic contacts and `https://example.test/#/login`, not a
real sign-in destination. Templates contain no passwords, verification receipts,
student names or student records. Names are escaped in HTML; payloads reject
unknown fields. A password-change template is only appropriate after the
password transaction and session revocation have successfully committed.

This does not enable delivery or change the existing MANUAL approval workflow.
Before integrating a provider, IT must configure a verified sender and a trusted
HTTPS public login URL from server configuration (never from a request). Confirm
recipient ownership separately: office identity/receipt checks do not themselves
verify an email address. Persist notification jobs with the business transaction,
deduplicate retries, record provider acceptance separately from delivery, and
keep passwords, receipts and message bodies out of logs. Do not call an email
provider from inside an approval database transaction. Email setup remains an IT
responsibility, not a Super Admin setting.

### Afaq Deployment Target

IT can run the offline configuration preflight from `backend`:

```bash
npm run deployment:check -- --env-file .env.production.example
```

The example intentionally exits with code 1 because deployment secrets and the
real school mapping are empty. Supply an explicitly selected, protected deployment
configuration file to check the actual settings; do not commit that file. The
command does not load the local `.env`, connect to services, change DNS, apply
migrations or print configuration values. Exit 0 means the automated configuration
checks passed, not that deployment is ready. Exit 1 means blocked settings; exit 2
means invalid CLI usage or an unreadable configuration file. Complete every
`MANUAL` item separately, including provider setup and verified email recipients.
Secret length/format checks cannot prove randomness: generate secrets securely.

Use `.env.production.example` as the configuration reference for the agreed
domain layout: frontend `https://afaq.africa`, API `https://api.afaq.africa`,
sender `noreply@afaq.africa`, and planned support mailbox `support@afaq.africa`.
These are deployment targets, not proof of domain ownership, working DNS,
mailbox creation or email delivery. The support address is reserved configuration;
it is not wired to the application's support UI or API yet.

The template deliberately leaves secrets, database URLs and the public school
code empty, so it cannot start against a guessed database or school. Configure
them in the deployment environment. Do not replace the local development `.env`.
Only the exact apex web origin is allowed; add `www` explicitly if it will be
served, or redirect it to the apex at the hosting layer.

Build the future production web client from `frontend` with:

```bash
flutter build web --dart-define=API_BASE_URL=https://api.afaq.africa
```

Do not publish or switch local clients to this API until DNS, HTTPS and the API
deployment have been verified. `EMAIL_MODE=disabled` remains mandatory for this
template: SMTP is not integrated with automatic account notifications. IT must verify domain ownership,
configure the selected provider's exact DNS records and test delivery before
enabling automatic delivery. No DNS values or provider credentials are
invented by this configuration.

### Running Offline Capture

`afaq.africa` is a planned domain, not a verified sender. There is no DNS or
provider integration yet. Use only synthetic data in the CLI sandbox:

```bash
# Run from backend. mktemp creates a private directory for this preview session.
export EMAIL_CAPTURE_DIR="$(mktemp -d /tmp/afaq-email-preview-XXXXXX)"
export EMAIL_MODE=capture
export EMAIL_FROM=noreply@example.test
export EMAIL_LOGIN_URL=https://example.test/#/login
npm run email:capture -- approved
npm run email:capture -- password-changed
```

The command prints a path to a private JSON file containing both text and HTML.
It never sends email, accesses the database or contacts a provider. `CAPTURED`
means saved locally, not sent or delivered. Capture is forbidden when
`NODE_ENV=production` and accepts only `.test` recipients, senders and login hosts.
`EMAIL_MODE=disabled` is the default; unsupported provider modes fail validation.
The current sandbox settings are consumed by the CLI, not the running API.

Files are published atomically with mode 0600 in an owner-only directory.
Repeated identical demo commands reuse the existing file; conflicting content
under the same key is rejected. Use a fresh temporary directory after changing
the templates. Temporary previews are not a durable notification queue and have
no automatic retention policy; remove your preview directory when finished.
Do not place it under a public web directory or commit captures to source control.

Verification: `npx vitest run tests/email-sandbox.test.ts tests/family-email.test.ts`
covers configuration, private files, concurrency, conflicting retries and blocked
real recipients. Provider credentials, durable jobs, verified recipients and real
delivery tracking remain separate work before enabling automatic notifications.

### Standalone SMTP Adapter

A Nodemailer SMTP adapter is implemented, independently of the capture CLI and
the registration/password endpoints. It has no automatic callers and does not
enable delivery merely because SMTP variables are configured. Keep the production
application's `EMAIL_MODE=disabled` until verified recipients and a durable outbox
are integrated. There is no public email-send endpoint or Super Admin email panel.

IT can prepare a separate protected configuration file with `EMAIL_MODE=smtp`,
`EMAIL_FROM`, `EMAIL_LOGIN_URL`, `SMTP_HOST`, `SMTP_PORT` (465 or 587), `SMTP_USER`
and `SMTP_PASSWORD`. Set `EMAIL_SENDER_VERIFIED=true` only after completing the
selected provider's sender verification. This is an operator acknowledgement,
not automatic proof of DNS or mailbox ownership. Never commit this private file.

```bash
# Offline configuration validation, no network connections.
npm run email:check-smtp -- --env-file /absolute/path/to/private-smtp-config
# Explicitly connect and authenticate, but do not send any email.
npm run email:check-smtp -- --env-file /absolute/path/to/private-smtp-config --connect
```

The check reads only the supplied file, not local `.env`. Exit 0 means the requested
check passed, 1 means a connection/authentication failure, and 2 means invalid
usage/configuration. Errors are redacted. Connection verification does not prove
sender authorization or inbox delivery. No actual provider has been contacted
as part of implementation; tests mock the transport.

The adapter requires TLS and certificate validation, uses bounded timeouts, and
disables file/URL content fetching and protocol logging, following the
[Nodemailer SMTP documentation](https://nodemailer.com/smtp).
Only strict Afaq template payloads are accepted; arbitrary MIME, attachments and
raw messages are not forwarded. The eventual worker must load matching recipient
verification from trusted storage, never from a request-supplied flag. Family
application approval alone is not email ownership verification.

Results distinguish `SMTP_ACCEPTED`, `REJECTED` and `UNKNOWN`; acceptance is not
inbox delivery. Exceptions/timeouts return `UNKNOWN` without provider text. Do not
blindly retry: a server may have accepted the message before the connection was
lost. A stable notification UUID becomes the Message-ID for correlation, but SMTP
does not guarantee deduplication by Message-ID. The future durable outbox must
handle leases, retries and ambiguous outcomes explicitly.

Verification: 54 targeted email/preflight tests and TypeScript checks passed.
The dependency audit reports 15 issues elsewhere in the installed dependency
tree (including one critical); Nodemailer is not listed in that report. This is
not a clean production security audit. Review and test dependency remediation
before production rather than applying unchecked bulk upgrades.

### Dependency Security Remediation (2026-10-09)

The follow-up remediation resolved the 15 issues noted above: the refreshed
lockfile audit reports zero known vulnerabilities. Install with `npm ci` to
reproduce the patched dependency graph, and run `npm audit --audit-level=high`
as CI now does. Existing deployments need a tested rebuild/redeploy; an installed
package update does not replace code already loaded in a running process.

Express 4.22.3 resolves proxy-addr 2.0.8, and Morgan 1.12.1, Vitest 4.1.11 and
tsx 4.23.15 raise the direct dependency minimums. Other affected transitive
packages are pinned by the lockfile. Prisma and its client remain 6.19.3.
The narrowly scoped `@prisma/config -> deepmerge-ts: 8.0.2` override addresses
[the deepmerge advisory](https://github.com/advisories/GHSA-ggr8-5vv4-36mx).
It crosses that transitive dependency's major version, so do not remove or update
it without repeating Prisma config-load, generate and isolated migration tests.
No real database migration is part of this dependency update.

To check an already-running disposable demo after a runtime restart, use its
private credentials file printed by `npm run platform:demo -- --start`:

```bash
npm run smoke:demo -- --confirm-local-demo /tmp/afaq-local-demo-XXXXXX/credentials.json
```

This accepts only the five synthetic `.test` accounts from a private demo file
and targets fixed loopback port 4087. It checks health, login, authorized read
endpoints and denied cross-scope access, then logs out its test sessions. It
never prints credentials/tokens or changes school records; login/logout audit
and session records are expected. It does not test the browser UI, issue family
numbers, send email, reseed accounts or migrate a database. A newly created demo
has new passwords unless the previous private credential file is explicitly
reused. Temporary demo files are not production backups.

`tests/dependency-security.test.ts` verifies the
[patched proxy trust behavior](https://github.com/advisories/GHSA-jqcg-44mw-7w3h)
and loads a temporary Prisma configuration through the real config loader.
Known-advisory checks supplement application testing and deployment review;
they do not prove that the system has no vulnerabilities.

Post-update verification passed: 115 targeted unit/HTTP regressions, 20 isolated
family integration cases, Prisma generation, typecheck and backend build. The
fresh-install runner applied all 38 migrations and checked repeat-deploy safety
on an isolated MariaDB database. The latest staging run passed all 17
real-service tests, including curriculum draft creation, multi-topic objectives,
many-to-many lesson links, cloning with fresh objective identities, direct
publication validation, immutable published content, assignment, school-subject
binding, class-version replacement/history, safe draft lesson/topic removal,
topic/objective/lesson search against the database, teacher class scoping, suspension
and restoration access checks, fresh-installer confirmation and non-empty-target
guards. No migration ran against the real `mms` database.
# Shared Curriculum

The platform `Curriculum & Subjects` workspace uses `/api/platform/curriculum`.
Only active Super Admin accounts can access these endpoints; school and IT
accounts cannot manage institution frameworks.

Super Admin owns the shared curriculum lifecycle: create a draft, edit any
unpublished version, validate its level, topics and measurable objectives, then
publish directly. Lesson plans may be included in a draft but are not required
for publication. There is no submit-for-approval step. Published versions are
immutable; changes require a new version. A framework can be assigned to one or
several active madrasas at once. Repeated assignment is idempotent. Assignment
means the version is available to that madrasa; it does not mean a class adopted
it or learners achieved its objectives. Assignment and audit writes share one
transaction. Legacy review records remain available for history but do not block
direct publication by Super Admin.

Draft topics and lesson plans can be removed by Super Admin. Removal is audited
and limited to unpublished versions. A topic cannot be deleted while one of its
objectives is linked to a lesson plan; remove or update those lesson links first.
Published versions remain immutable.

`GET /api/platform/curriculum` supports paging, review-history filtering,
single-version lookup and search across subject, level, description, topic title,
objective code/description/criteria, and lesson title/activities. The platform
page reports publication, active madrasa assignment, school-subject mapping and
class adoption as distinct steps. Suspended madrasas are excluded from active
assignment totals, but their assignments and class adoptions remain visible as
history; the school API blocks access while suspended, and reactivation restores
the existing records. Opening a cloned draft's version history shows
its published source version and the reason recorded at clone time, using the
platform audit trail rather than duplicating lineage data on the curriculum row.

Before assigning, Super Admin may call
`GET /api/platform/curriculum/:id/assignment-preview?organizationId=...` for a
read-only summary of the published framework, madrasa branches, class counts by
level/year, and active local subjects. Exact subject-name matches are suggestions
only; the school administrator still chooses the local subject during class
adoption. The preview contains no learner-level records and creates no assignment.
Only active madrasas can be previewed for a new assignment; the assignment write
rechecks that status to avoid trusting stale preview data.

### Class curriculum adoption

`GET /api/school-curriculum` exposes published assignments within the authenticated
madrasa. Madrasa admins see their madrasa's classes and active school subjects;
teachers only see curriculum adopted by classes in their assignment scope. Tenant,
branch and teacher scope are enforced server-side. IT/security and accountant roles
do not receive curriculum access.

`POST /api/school-curriculum/adoptions` is available to madrasa admins only and
accepts `assignmentId`, `classId` and an existing `subjectId`. The first class
adoption binds that madrasa's curriculum assignment to the chosen school subject;
other classes adopting the assignment must use the same subject. Invalid,
inactive, cross-madrasa or out-of-scope records are rejected. Repeating the same
adoption is idempotent. Replacing a class's current version writes a history row
and audit event in the same transaction; it does not overwrite learner/report
history or count as teaching or achievement.

The school workspace Curriculum page shows topics, measurable objectives and
shared lesson plans as read-only references. Adoption does not create learner
achievements, assessments, delivery records or attendance. The online delivery
write API below is a separate increment; the teacher UI supports online
confirmation, while assessment linkage remains unfinished.

### Online lesson delivery backend

The school curriculum list includes current-version `teachingCoverage` for each
visible class adoption, using a single scoped grouped delivery query. Repeated
deliveries of one lesson count once; previous-version deliveries remain in history
but do not increase current-version coverage. Class cards show taught/total lessons,
not learner achievement. Closing a successfully confirmed teaching dialog reloads
the list from the server; closing a failed confirmation does not increase coverage.

`POST /api/school-curriculum/deliveries` accepts only `classCurriculumId`,
`assignmentId`, `lessonId` and a UUID `clientEventId`. Only an active teacher
assigned to that class may record teaching. The active madrasa/branch scope,
active subject and adopted published version are checked server-side. The
server records the time; this endpoint does not support backdated/offline events.

The delivery and audit entry are atomic. Reusing the same event ID with the same
payload returns the original record after permission rechecks; changing its
payload returns 409. On a concurrent-write 409, retain the event ID for retry.
Class version upgrades do not rewrite the stored assignment or lesson ID.
An old event may be retried after upgrade, but a new event against the replaced
assignment is rejected. Serializable transactions protect the adoption snapshot.

This records a teacher's declaration of teaching, not student attendance,
assessment or achievement. Teachers can open Shared lesson plans and choose
Record lesson taught, select their adopted class, and confirm. The UI blocks
repeat clicks while sending and reuses the event ID after a failed request,
including closing/reopening the dialog within the same page visit. A confirmed
event cannot be submitted again for that class/lesson during that visit. Pending
IDs are in memory only: they do not survive page disposal or browser reload.
The warning on uncertain outcomes asks the teacher to retry before leaving.
This is not an offline queue or a durable duplicate-prevention UI across visits.
`GET /api/school-curriculum/deliveries?classCurriculumId=...&page=1` returns
20 records per page with `hasMore`, newest first. It rechecks the active account
and class/branch/madrasa scope on every request. Admins and assigned teachers
can open Teaching history beside a class adoption. History includes earlier
curriculum versions and displays the recorded lesson, version, teacher name
and local date/time; client event IDs and account contact details are not returned.
Pagination is offset-based; refresh page 1 to see newly recorded teaching.
The response also includes `pendingLessons`: up to 10 lesson IDs and titles in
curriculum order from the current adopted version without a teaching record.
The history dialog expands this list and shows how many of the remaining lessons
are displayed. This is a planning aid, not a claim that learners have failed or
that teaching outside the system has not occurred. Old-version records never
hide a new-version lesson, even if the titles match. `pendingPage` (default 1,
range 1..10000) paginates this list independently of history `page`. The response
includes `pendingPage` and `pendingHasMore`; the dialog keeps the lesson list
expanded across navigation and retries. Both lists use offset pagination, so
concurrent teaching records can move pending lessons between pages.
`Refresh history` in the dialog reloads both lists from page 1 and retains the
expanded lesson section. Loading hides stale results and navigation; a failure
offers retry without presenting old coverage as newly fetched data. This refresh
uses the existing scoped read endpoint and does not write teaching records.
The history response also includes `teachingCoverage` for the current adopted
version: distinct lesson IDs recorded as taught and total published lesson plans.
This summary covers the entire class history, not just the current page. Repeated
teaching events count once per lesson; records from replaced assignments do not
contribute to the new version. A version with no lessons has no applicable coverage
percentage. This is teacher-reported teaching coverage, not assessment coverage or
learner achievement. Full institutional reports and persistent offline event
storage are not implemented yet.
Learning Oversight now has an initial read-only assignment report at
`GET /api/platform/curriculum/oversight`, opened from the Learning Oversight
sidebar destination or Curriculum in the Super Admin workspace. Both entry points
use the shared workspace header/footer and selected navigation state; IT has no
destination for this report. In-page Refresh keeps the selected destination.
After the existing authenticated session restoration, the workspace restores its
last permitted destination from browser sessionStorage. Only the page name is
stored under an account/role-specific key; no credentials, filters or report rows
are persisted. Unknown/forbidden destinations fall back to Overview. This is a
same-tab navigation preference, not a URL deep link or native-app persistence.
It rechecks active platform account and curriculum permission,
supports madrasa-name, subject and level filters, and pages 20 assignments at a
time. Optional `adoption=with|without` filters current class adoption records in
the database before pagination. Omitting it includes all assignments. A version
without current adoptions may have been replaced; it is not automatically a
late-onboarding madrasa. The UI explains this distinction and resets the adoption
filter with Clear filters.
Optional `status=ACTIVE|TRIAL|SUSPENDED|PENDING_ACTIVATION` restricts the
madrasa's current status, combined with name and adoption filters before paging.
The UI keeps the selection unapplied until Apply filters and resets it on Clear.
Omitting status includes all statuses, with each row labelled explicitly.
The UI labels applied filters separately from unsubmitted edits; Refresh,
retry and pagination retain the applied filter set. Clear filters resets both the
inputs and applied set. The report uses responsive summary cards and a teaching
coverage table. Summary totals are explicitly limited to the current page and
count class adoption records, not unique classes or institution-wide totals.
The Qur'an side panel explicitly marks passage assessment integration unavailable;
it does not infer recitation, hifz or revision achievement from framework adoption.
Widget regression tests verify that a late earlier response
cannot replace the latest report or expire the session after a newer request.
Text filters validate the server's trimmed length limits (madrasa/subject 120,
level 80) before issuing a request, retaining the displayed report on invalid input.
Empty later pages are distinguished from no matching assignments on page one.
Empty or failed later pages offer a return to page one using the applied filters;
retry stays on the failed page. Unsubmitted filter edits remain unapplied.
Each row reports current class adoptions and distinct class/lesson teaching
records for that assignment/version, not historical adoption totals. Repeated
teaching counts once per class; replaced-version records are not transferred.
Inactive madrasa/subject records are labelled, not represented as active access.
No learner records or teacher contact details are exposed. These are all-time
snapshots: `generatedAt` is the server report-generation time, displayed in UTC,
not the last teaching event or a live-data guarantee. Missing timestamps are
labelled unavailable; failed refreshes do not show a previous timestamp as current.
The UI distinguishes expired sessions and unavailable account access from generic
load failures without displaying internal server error messages. The report uses
teacher declarations; monthly reports, assessment coverage and export remain
unfinished.
Migration `202610201000_curriculum_lesson_delivery` is supplied
but has only been applied to the disposable test database.

### Curriculum foundation acceptance checkpoint (2026-10-20)

Browser verification: 49 tests passed on Chromium using Flutter's
`--platform chrome` runner across `unified_login_test`,
`curriculum_delivery_test`, `curriculum_delivery_history_test`,
`school_curriculum_test` and `curriculum_oversight_test`. These use mocked API
responses, including session/access failures and mobile/desktop viewport sizes.
They are not live-backend end-to-end or physical-device tests.
The four curriculum suites are now included in `scripts/test-platform-web.sh`
alongside the existing platform suites; the full expanded script was not rerun
as part of this targeted browser check.

Latest verification rerun: the targeted `curriculum-oversight`,
`platform-curriculum` and `school-curriculum` backend suites passed 91 tests,
the isolated fresh-install/curriculum runner passed 17 integration tests, and
`npm run typecheck` passed. This verifies test services, not local application
availability: the separate `http://127.0.0.1:4000/api/health` check could not
connect during this run. No browser or physical-device acceptance is implied.

Verified with `npm run test:platform:staging -- --fresh-install --curriculum`
against disposable MariaDB and Redis (17 tests passed). The curriculum scenario
covers direct publication, school assignment, subject mapping, class adoption,
teacher visibility before and after adoption, and a version upgrade. Assigning
version 2 does not change the teacher's version 1 until a madrasa admin adopts
version 2. Teachers cannot perform that adoption. The old published content is
compared with its complete pre-upgrade snapshot, and adoption history remains
visible. Rejected topic/lesson edits retain timestamps and objective links and
can be corrected without a false successful audit entry.

The targeted backend validation/route suites passed 114 tests; six Flutter
curriculum suites passed 49 widget tests, including desktop/mobile layouts,
retained forms, conflict recovery, objective removal/undo and unsaved-topic
protection. TypeScript typecheck and analysis of the five curriculum UI files
also passed. These are service/database and widget checks, not a browser-driven
cross-role end-to-end test or a physical-device acceptance test.

This originally closed the authoring/assignment/read-only classroom reference
checkpoint, not the entire learning module. Subsequent increments added online
teacher delivery records and version-specific teaching coverage as described
above. Assessed objective outcomes and their reporting links are still unfinished;
teacher-reported teaching is not evidence of learner achievement. Opening a
framework is not a teaching event. Persistent offline learning events and their
permission rechecks also remain separate work. No populated school database or
production deployment was changed by this check.

Migrations currently defined for these additions are
`202610160300_curriculum_versions`, `202610162000_class_curriculum`,
`202610191000_class_curriculum_history` and
`202610191100_curriculum_assignment_subject`. Generate the Prisma client and apply
pending migrations through the normal deployment process; do not use `db push` on
production or apply migrations to a populated environment without reviewing every
pending migration first. No production migration has been applied by local demos.

Tests: `npm test -- tests/platform-curriculum.test.ts` and
`npm test -- tests/school-curriculum.test.ts` cover validation, roles and scoped
API behavior with isolated Prisma mocks. To verify the schema and actual
assignment/adoption/history writes together on disposable MariaDB and Redis, run
`npm run test:platform:staging -- --fresh-install --curriculum`. The runner uses
a private temporary database and removes it afterward; it does not use the
configured school `DATABASE_URL`. To run the complete backend suite against that
same isolated, freshly migrated database instead of the possibly stale local
`.env` database, use `npm run test:platform:staging -- --fresh-install --all-tests`.
To isolate class-scope relation checks, use
`npm run test:platform:staging -- --fresh-install --class-management`.

## Superadmin Donors & Funds

`GET /api/platform/funds?month=2026-10&currency=TZS&page=1` requires an
active, verified platform session with `fundraising.oversight.read` (SUPER_ADMIN
only). It is read-only and aggregates registered madrasa fundraising records;
it is not an institution bank ledger. No schema migration or demo reset is needed.

Monthly commitments use pledge due dates. Receipts use received dates, exclude
voided donations, and remain separate from commitments. Outstanding amounts use
payments linked to each pledge before the following UTC month, capped at zero per
pledge. Currencies are never added together. Donor counts are unique within each
madrasa, not recurring-donor counts. The directory is paginated in batches of 10;
summary totals cover the entire selected month and currency, not just that page.

The frontend's CSV exports these summary totals, not the paginated directory.
Institution expenditure, available balance, approval requests and a full ledger
report are not integrated. Do not infer them from donation receipts. Backend tests:
`npm test -- tests/platform-funds.test.ts`; frontend tests:
`flutter test test/platform_funds_page_test.dart`.

### Donation receipt SMS (Meseji)

The first increment is transactional thank-you SMS, not fundraising campaigns.
Review and apply migration `202611010100_donation_sms` using the normal migration
process before enabling it. No production migration is authorized by this change.
Set `SMS_PROVIDER=meseji`, `MESEJI_API_KEY`, the approved `MESEJI_SENDER_ID`,
`SMS_ENABLED=true` and `DONATION_SMS_ENABLED=true`, then restart the API.
Sending is deliberately disabled by default. No existing donations are backfilled.
The adapter uses the official HTTPS Meseji endpoint; it does not forward keys to
arbitrary configured hosts. Secrets stay on the backend.

New received donations create a unique outbox record in the same transaction.
HTTP retries return the existing donation without creating another notification.
The API worker checks the queue every 30 seconds, rechecks receipt/organization
eligibility and reads the donor phone at dispatch. Invalid numbers, voided
donations, inactive madrasas and notifications older than 24 hours are skipped.
The worker uses an atomic claim so multiple API instances cannot send one pending
record concurrently. A missing queue table is a deployment error: keep the flag
off until the migration is applied.

`ACCEPTED` means queued by Meseji, not delivered to the phone. Timeouts, malformed
responses, provider 5xx and interrupted workers become `UNKNOWN`, not automatic
retries: the published provider contract does not document an idempotency key.
Known rejections become `FAILED`. Provider reconciliation and a reviewed retry
action are still pending; never reset UNKNOWN/SENDING jobs to PENDING blindly.
No SMS content, phone numbers or API secrets are logged.

Superadmin sees the latest 20 statuses via `/api/platform/funds/messages`.
The panel is read-only. When the service is disabled, its UI initially displays a
clearly labelled Demo preview with synthetic receipt activity and an example
reminder schedule. View live status switches back to the actual API state;
preview does not write data, enable delivery, or create scheduled jobs. A failed
API request is shown as an error, not silently replaced with sample records.
Scheduled pledge reminders, opt-in/opt-out controls and
delivery confirmation polling are not enabled in this increment. These require
separate implementation before contacting donors with reminder campaigns.
Tests: `npm test -- tests/donation-sms.test.ts tests/platform-funds.test.ts`.

### Manual donor messages

Donors & Funds now opens a manual workspace with Compose, Sent messages and
Drafts. The old automatic receipt preview is no longer the main messaging UI.
Superadmins can search donors by name/madrasa, record or withdraw SMS consent,
write a message, save a draft and review the exact recipients before queueing.
The UI shows stored text, recipient name/number/madrasa, author and recipient
status. History and drafts are scoped to the signed-in superadmin. IT and school
roles cannot use these platform endpoints. Consent changes and queued messages
are recorded in the platform audit trail.

Migration `202611010200_manual_donor_messages` adds consent fields and durable
message/recipient records. It and the receipt SMS migration have been applied to
the shared LOCAL development database only, with no reset or demo data deletion.
No production migration has been run.

Routes under `/api/platform/funds/messaging`:
- GET `?tab=drafts|sent&page=1`: own saved messages and recipient outcomes.
- GET `/recipients?q=...&page=1`: active-madrasa donors and eligibility.
- POST `/recipients/:id/consent`: `{optedIn, note}`; requires an actual donor decision.
- POST `/drafts`: `{id?, revision?, body, donorIds}`; maximum 100 recipients and 1000 characters.
- POST `/:id/send`: `{revision}` after review; replay does not enqueue twice.

Only opted-in donors with valid phone numbers are eligible. Duplicate phone
numbers in one selection are rejected. Queued messages are immutable. Phone,
consent, school status and sender access are rechecked at dispatch; changed or
withdrawn recipients are skipped. UNKNOWN results are not blindly retried.
Provider acceptance is not a delivery confirmation; delivery polling, reviewed
retries and scheduled reminders remain unfinished. Long messages may cost more
than one SMS; the UI does not promise a provider price or exact segment count.

Manual dispatch additionally requires `DONOR_MANUAL_SMS_ENABLED=true`, the shared
`SMS_ENABLED=true`, Meseji credentials and an approved sender ID. Both feature
flags remain false in local development. Drafting and history work without
enabling dispatch. No real SMS was sent during implementation/testing.

Tests: `npm test -- tests/manual-donor-messages.test.ts` and
`flutter test test/donor_messaging_workspace_test.dart` (from frontend).
Local database integration check (synthetic changes rolled back, no sends):
`node --import tsx scripts/check-manual-donor-messages.mjs --confirm-local-development`.
# RodSMS and Meseji selection

## Branded financial PDF

### Shared report branding and export coverage

PDFs embed the real Afaq logo derived from `frontend/assets/3.svg`; see
`backend/assets/branding/README.md` for regeneration. Keep backend assets in
deployment packages. Student learning PDFs, funds summaries and the new
tabular exports share navy/gold branding with repeating headers and footers.

Web download buttons are available in Donors & Funds, Madrasa directory,
annual finance reports and existing published student report views. CSV remains
available for spreadsheet use. Additional scoped PDF APIs reuse existing CSV
export services and their permission checks:

Student registry, payment activity and the daily attendance register now also
offer the shared PDF download button. Student search/class/status and payment
search/status/channel/invoice filters are applied server-side. Attendance uses
the selected class/day plus name/status filters; it exports saved attendance
only, not unmarked students or another class's records. CSV exports keep the
same filtering rules. Uploaded lesson documents remain original files and are
not rewritten as Afaq reports.

- `/api/reports/students/pdf`
- `/api/reports/payments/pdf`
- `/api/reports/attendance/pdf`
- `/api/reports/finance/monthly-summary/pdf`
- `/api/platform/madrasas/pdf`

These return JSON `{ success, data: { fileName, base64 } }`. Existing filter
parameters are unchanged. Madrasa PDF export uses the existing 5000-record
limit and rejects larger selections. Institution-wide aggregated reports are
not yet implemented. Native Android/iOS PDF file saving remains unsupported by
the existing shared download adapter; this change does not claim native support.

`GET /api/platform/funds/pdf?month=2026-10&currency=TZS&page=1` returns
the same permission-checked snapshot as the funds overview, rendered as an
Afaq navy/gold A4 PDF (base64 and filename). The web dashboard offers Download
PDF alongside CSV. Summary totals cover the selected month; the detail table
contains only the requested directory page and explicitly states that scope.
No donor contact data is exported. Headers and page-number footers repeat.
This is a financial summary, not the full Institutional Reports module shown
in the design reference, and not a bank balance/expenditure report.

For a synthetic two-page visual fixture, run
`AFAQ_PDF_PREVIEW=true npx vitest run tests/platform-funds-pdf.test.ts` from
backend. It writes `/tmp/afaq-financial-summary-preview.pdf` without DB access.

Both donor-message workers support `SMS_PROVIDER=meseji` or
`SMS_PROVIDER=rodsms`. Meseji remains the existing default. For RodSMS, set
`RODSMS_API_KEY` in the private backend `.env` and keep
`RODSMS_SENDER_ID="AFAQ"` (uppercase, approved in the RodSMS account).
Restart the backend after changing provider or credentials. Never put keys in
Flutter, example files, or Git.

Sending also requires `SMS_ENABLED=true` and the relevant feature flag:
`DONOR_MANUAL_SMS_ENABLED=true` for manually composed donor messages or
`DONATION_SMS_ENABLED=true` for donation receipts. Leave these off until ready
for billable sends. Existing consent and server permission checks still apply.

The RodSMS adapter uses `POST https://www.rodsms.com/api/v1/messages` with
Bearer authentication, as documented at https://www.rodsms.com/docs.
Accepted means queued, not delivered. Delivery polling/webhooks are not yet
connected. Timeouts and uncertain responses are not retried or sent through
the other provider. History uses provider-neutral status labels; existing
records do not contain a separate provider field. Pending jobs use the selected
provider when the worker starts, so drain the queue before switching providers.

RodSMS requests include an `Idempotency-Key`. Queue workers derive a stable key
from the persisted message/recipient or receipt record, keeping manual messages
and receipts separate. This provides provider-side duplicate protection in
addition to atomic queue claims. Uncertain jobs still require investigation;
automatic retries and cross-provider fallback remain disabled.

Run `cd backend && npm run sms:check` to check RodSMS configuration, credit
balance and whether the configured sender ID is approved and active. This
uses only GET requests, sends no SMS, and does not change feature flags.
The API key needs `sms:read` for this check; a successful check does not
verify `sms:send`. No API keys or raw provider responses are printed.
RodSMS currently documents handset delivery status as `not_available`;
queued or network-submitted messages must not be labelled delivered.

## Institutional Reports

### Shared runtime updates and form safety

`live_data.dart` registers authenticated read callbacks at the school AppState
and platform API boundaries. Shared `PageResult` consumers (including school,
teacher, family and finance screens), school curriculum and oversight result
panels can refresh without remounting their page. Successful or failed write
completion requests revalidation; timers also check every 30 seconds while active.
Requests do not replay mutations, PDF downloads or exports. Session ownership,
out-of-order results and permission failures are checked before applying data.

The policy is deliberately conservative: a result subtree containing a Form,
editable text, checkbox, dropdown, radio or slider does not auto-refresh, even
after focus leaves the field. Modal dialogs pause background result updates.
An in-flight response is discarded if an editor opened before it returned.
Save/reload remains owned by that form, with existing conflict handling intact.
This prevents a background update from replacing an unsaved draft; it does not
add offline persistence or protect against manually closing/reloading the browser.

Coverage is not yet universal: manually loaded state pages and futures assembled
with `Future.wait` or other wrappers that discard the registered read callback
still need explicit integration. Search controls inside a result also pause it
under this conservative rule. Do not remove those safeguards to force updates.
Tests: `frontend/test/live_data_test.dart` covers timers, write invalidation,
permission loss, inline drafts, modal drafts and an in-flight editor race.

The custom madrasa directory now uses lifecycle-aware polling and shared write
notifications too. It preserves filters and pagination, defers while search
text differs from the applied query, and pauses for profiles, dialogs, exports
and writes. Late replies are discarded after a filter change or profile opens.
Connection errors retain rows with a stale notice; access errors clear them and
stop polling. Tests: `frontend/test/madrasa_automatic_updates_test.dart`.

The Report screen checks source data and history every 30 seconds while active,
and on app resume. It preserves form selections, history page and saved draft IDs.
Polling pauses during saves and when another route/dialog is open; requests do
not overlap. Transient failures retain the last data with a stale notice and
retry on the next interval. Authentication/permission failures clear the data
and stop automatic requests. Persisted report snapshots/PDFs are never rewritten
by this refresh. This is runtime data polling, separate from development hot
reload. Donors & Funds now shares the same lifecycle-aware update scheduler:
its financial overview refreshes without resetting month, currency, page or the
message composer. Transient errors keep the current data and show a stale notice;
401/403 removes the financial data and stops polling. Out-of-order filter
responses are ignored. This does not automatically send SMS or refresh the SMS
history; other dashboard screens have not yet been migrated.

Superadmin navigation now includes Institutional Reports. Select a month,
madrasa scope and sections, preview the source-record summary, then generate
a persisted draft. Recent reports download the saved snapshot as an Afaq-branded
PDF; they do not silently query newer classroom data. Generation has a stable
request ID for safe retries and records an audit event. All endpoints recheck
the active platform account and the superadmin-only `institution.reports.manage`
permission. School and IT roles cannot use them.

Endpoints under `/api/platform/institution-reports`: `GET /options`,
`POST /preview`, `POST /`, `GET /?page=1`, and `GET /:id/pdf`.
The new `202611020100_institutional_reports` migration adds snapshot storage.
It was applied to the shared local development database only; no data was reset.

Current scope: attendance record counts, recorded curriculum lessons taught,
non-voided Quran observations, confirmed donation receipts separated by currency,
and support notes open at the month-end boundary. Monthly timestamps use UTC.
Readiness means source records exist, **not** that a monthly report was submitted.
Counts are not unique learners or attainment. Zero records does not prove no
activity. Formal monthly submissions/approval, teacher-feedback narratives and
responsibility assignments are not implemented in this report. Only monthly
summary PDF is available; native Android/iOS PDF saving remains unconnected.

Checks: `npx vitest run tests/institutional-reports.test.ts tests/tabular-report-pdf.test.ts`
from backend; `flutter test --no-pub test/institutional_reports_page_test.dart`
from frontend. Synthetic fixtures only. The local HTTP smoke check also verified
preview, generation, idempotent retry, saved history and PDF download.
# Security incident register

The IT console uses `/api/platform/incidents` for persistent incident records.
Apply migration `202611030100_security_incidents` to the intended development
database before using the register. Do not reset or reseed the database.

Only active IT_SECURITY platform accounts can list, create or update incidents.
New incidents are assigned to the recording account. Updates require the current
revision and a response note; concurrent stale updates return HTTP 409. Response
entries are appended, and there is no delete endpoint. Creation and updates also
record platform audit events without copying incident descriptions or notes.

Device trust, automatic alert detection, owner reassignment and notifications
are not implemented by this register. Do not include secrets or learner records
in incident descriptions. Monthly resolution counts use UTC.

### Backup restore-test requests

GET and POST `/api/platform/backups/requests` are restricted to active
IT_SECURITY accounts. The UI records a snapshot reference and reason/scope for
an isolated test; these immutable requests use the existing platform audit table.
No migration is needed. Retries with the same actor and requestId return the
original request; changed details for that ID return 409. Lists are paginated.
Do not enter secrets, signed storage URLs or learner records in these fields.

This integration records requests only. It does not validate the supplied
snapshot reference, enqueue a restore, approve production recovery, create
backups or verify recovery evidence. Backup inventory and the isolated restore
worker still need an actual backup-provider integration. Their UI remains
unverified rather than displaying sample successes.

### IT received-update metadata

`GET /api/platform/sync/received?page=1` requires an active IT_SECURITY account.
It reads accepted `curriculum.lesson.taught` audit entries, returning only receipt
ID, madrasa ID and server audit timestamp. It excludes teacher/student identity,
lesson payloads, IP addresses and audit metadata. Pagination is 20 entries.
The UI checks again every 30 seconds while the page is active, retaining previous
results with an error warning if the check fails. No database migration is needed.

This is not device telemetry: online/offline origin is unknown. Device reporting,
pending local updates, conflict persistence and review assignment are still not
connected. Received-event totals must not be presented as synced-device counts.

### Integration configuration visibility

GET `/api/platform/integrations` is restricted to active IT_SECURITY accounts.
It returns allowlisted configuration status for login, SMTP/SMS, payments and
Quran content, plus the validated server timezone. It never returns credentials,
hosts, sender addresses or raw environment objects. Configured does not mean a
provider connection has been tested. This endpoint sends no messages and performs
no provider requests. Login mode is taken from the router's actual login options.
Rotation requests, configuration writes and policy changes are not implemented.

### Incident filters and safe creation retries

GET `/api/platform/incidents` accepts `page`, `status` (OPEN, INVESTIGATING,
RESOLVED) and `priority` (LOW, MEDIUM, HIGH). The register and its total use the
filters; summary counts remain global. All requests still require active IT access.

POST `/api/platform/incidents` accepts an optional `requestId` (16-80 letters,
digits or hyphens). The UI generates one per creation dialog and retains the
submitted payload on retry. Actor-scoped deterministic IDs and immutable upserts
prevent duplicate incidents, initial entries and creation audit events. Changed
content using the same key returns 409. Legacy callers without requestId retain
their existing behavior and do not get retry deduplication.

After an unconfirmed creation, fields remain locked and Save retries the same
payload. Closing the dialog loses that retry key: check the register before
starting another creation. Status updates use revision conflict checks and the
response retry receipt described below. No new migration is required.

### Safe response retries

Incident updates now also accept an optional actor-and-incident-scoped `requestId`.
The response entry, revision change and audit receipt are committed in one
transaction. Repeating the same request returns the current incident without
reapplying an older status or duplicating its response history. Reusing a key
with changed revision, status or note returns 409. Every retry rechecks active IT
access. Audit receipts store a payload fingerprint, not the response text.

The response form retains and locks the submitted fields after an unconfirmed
save, so Save retries the same request. A genuinely stale revision still requires
closing the form and reloading before a new update. Concurrent requests can also
receive a revision conflict; a subsequent identical retry can confirm the saved
response. Closing the form discards its retry key, so check history before making
a new submission. Legacy callers without requestId retain revision protection
but do not get replay confirmation. No migration or provider setup is needed.

### IT form session ownership

Incident create/update and isolated restore-test request dialogs use the console's
session-tracked presenter. Session expiry closes these dialogs. Their request
callbacks remain bound to the session that opened the form, even after a parent
rebuild; a replacement login cannot submit an older form under the new account.
Platform API calls also check session ownership before a deferred request starts.

Network failures retain form input while the dialog is open. Drafts are not
persisted across expiry, logout or closing the dialog. These client checks do not
replace server-side authorization. Regression tests cover both forms on expiry
and login replacement, including a parent rebuild before submission.

Restore-test forms also freeze the trimmed snapshot reference and reason on the
first valid submission. An unconfirmed save keeps those fields locked and retries
the same request ID and payload. A confirmed retry closes the form and reloads
request history. To change the details, cancel and check history before creating
a new request: the earlier submission may already have been saved. This records
a request only; no backup worker or restore execution is connected by this flow.

Restore request history checks for updates every 30 seconds while visible and
active. It pauses for the entire restore form lifetime and during data writes.
Responses arriving after editing starts or a write occurs are discarded. Network
errors retain previously loaded history with a stale-data notice; permission or
session errors clear history and stop automatic polling. This is polling of
recorded requests, not live backup execution monitoring.

Security incident lists and the selected incident also poll every 30 seconds
while visible and active. The current page and status/priority filters are reused.
Polling pauses while a create/response form is open or a write is in progress;
background results cannot replace a newer manual selection or filter request.
Transient failures retain the prior view with a stale-data warning. Session or
permission failures clear the incident view and stop background polling. This
refreshes recorded incidents; it does not detect security threats automatically.

### IT regression verification

The focused IT regression run covers overview/navigation, responsive layouts,
access, sessions, audit, health, incidents, updates, backups, sync and integrations:
77 Flutter tests passed. The API-session suite separately passed 7 tests, including
two additional cases proving an old form callback sends no HTTP request after
logout or replacement login, while a newly bound callback remains usable.
The backup-request, security-incident, integration and sync backend unit suites
passed 36 tests. Flutter analysis reported no issues. These mocked/widget checks
do not establish live provider delivery, restore execution or production readiness;
no database reset or migration was performed for this verification.

The received-learning-updates view now uses the shared lifecycle-aware refresh
controller. It pauses in the background and checks again when the app resumes.
Transient failures retain previous metadata with a warning; session/permission
failures clear receipts, counts and the last-checked timestamp and stop polling.
Changing pages clears the old timestamp. Device reporting and conflict resolution
remain unconnected: received teaching events are not proof of device sync.

IT can choose `Investigate receipt` to open an incident draft from a received
teaching event. Only the displayed receipt ID, madrasa reference and receipt time
are copied into an editable description. No learner data or arbitrary event
payload is copied, and no incident is created until the operator supplies a
summary and saves through the existing authorized incident endpoint. This is a
human investigation shortcut, not an automatic failure classification or a
database-enforced receipt-to-incident relationship. The draft is not persisted
until saved; cancelling or navigating away must not be treated as a saved report.

If the incident list initially fails to load, the receipt draft remains available
through `Continue receipt draft`, explicitly marked as not saved. Session/access
denial disables creation until access is verified again. Opening the draft consumes
the prefill once; cancelling it leaves subsequent new incident forms blank.
This is in-memory recovery on the current page, not offline draft persistence.

### Chromium IT flow verification

On 2026-11-02, 28 tests passed in Chromium across receipt-to-incident navigation,
integration settings, received sync metadata, restore requests and incident
records. Coverage includes narrow/wide navigation, retained form input after
failed saves, stable retry payloads, stale-response protection, polling pauses
while editing, and clearing protected data after access denial.

Run from `frontend` with Flutter on PATH:

```bash
CHROME_EXECUTABLE=/usr/bin/chromium flutter test --no-pub --platform chrome --reporter expanded test/platform_sync_incident_navigation_test.dart test/platform_integrations_page_test.dart test/platform_sync_register_test.dart test/platform_backup_requests_test.dart test/security_incident_register_test.dart
```

These tests execute Flutter in a real browser with mocked API responses. They do
not verify live SMS/email delivery, actual backup restoration or production
connectivity. No demo records were changed by this run.

System Health can now open an incident draft from a fresh failed database or
Redis connectivity check. The draft contains only the allowlisted service names
and check time, never raw probe details. The action is disabled while loading,
after a load error, or when the snapshot is at least 60 seconds old. Opening a
draft does not save an incident or establish a breach: IT must supply a summary
and save through the existing incident endpoint. Cancellation consumes the draft
so a later new incident does not inherit the previous investigation context.

### IT access and session regression checkpoint

On 2026-11-02, after commit `85ce69e`, a combined run of 17 Flutter test files
passed 94 tests. It covered account access/history, audit filters and navigation,
API session binding, dialog/form expiry, logout, session revocation, stale-list
handling, health freshness and investigation draft navigation. Backend unit
tests for platform sessions, audit, health and integrations passed 31 tests.
These were mocked widget/unit tests, not a production or live-provider test.

Access, audit and session pages hide unverified rows during loading/errors and
disable pagination until a successful read. Local search remains intact. Account
review dialogs are removed when their data changes or their owning page closes;
unrelated dialogs are not removed. Health views do not infer availability from
empty or unrecognised checks, and expired evidence cannot open an incident draft.

Remaining integrations are explicit: device trust/telemetry,
backup/restore execution and configuration-change/credential-rotation workflows
are not completed by these UI checks. Existing checks must not be described as
security scanning or proof that recovery works. No demo reset, migration, live
message delivery or production deployment was performed for this checkpoint.

### IT audit PDF export

Audit Logs now offers the shared Afaq-branded PDF download in the web portal.
It exports only the current page's visible search results (1 to 20 event IDs),
not every event matching the server filters. Date/action/role filters determine
the page, and local search narrows the selection. Loading, failed and empty
views disable export without clearing the search.

`POST /api/platform/audit-events/pdf` accepts only `{ ids: [...] }`. The service
rechecks active IT permission, reads records from the database and excludes all
event metadata. Other roles cannot export the technical audit. Missing records
reject the entire selection. Report generation records `platform.audit.exported`
with a unique export reference before returning the PDF; an audit-write failure
prevents a successful response. Generation is not proof of download or reading.

Verification on 2026-11-02: 76 backend audit/export/governance tests, 3 shared PDF
renderer tests and 17 Flutter audit/session tests passed. Flutter analysis passed.
The export tests use synthetic records and mocked database transactions; they
do not constitute a live database/browser download test. No demo data was reset.

Browser follow-up on 2026-11-02: three Chromium tests passed for the actual
Audit Logs PDF button. They check the filtered IDs in the POST body, suppression
of repeated clicks during generation, and the browser Blob/download handoff.
Denied permission and session expiry while waiting both prevent the handoff;
the search text remains unchanged. Static analysis of the test passed.

```bash
cd frontend
CHROME_EXECUTABLE=/usr/bin/chromium flutter test --no-pub --platform chrome --reporter expanded test/platform_audit_download_browser_test.dart
```

These tests mock HTTP responses and intercept the browser anchor click so no
test files are saved. They verify download initiation, not a completed disk
download, live database authorization or the contents of a real exported PDF.
The shared renderer and backend export have separate tests described above.

HTTP follow-up on 2026-11-02: 76 tests passed across `platform-routes.test.ts`,
`platform-audit-export.test.ts` and `tabular-report-pdf.test.ts`. Eight new route
cases exercise the real Express router, signed JWT verification and service.
The successful request renders actual PDF bytes and records export generation;
missing credentials, school tokens, revoked/expired sessions and Superadmin
access are rejected. Client-supplied report contents return 422; a missing event
selection returns 409 rather than a partial PDF. Responses use `no-store`.
Prisma is mocked: this does not verify a database transaction rollback or a
live deployment. Existing demo records and running servers were not changed.

```bash
cd backend
npm test -- --run tests/platform-routes.test.ts tests/platform-audit-export.test.ts tests/tabular-report-pdf.test.ts
```

### Integration service navigation

Each service in IT Integrations now opens its own configuration view directly.
Rechecks clear the previous snapshot while loading, without resetting the tab
or selected service. Six Flutter widget tests passed, including 320px and
1440px layouts, refresh selection preservation and permission-denial handling;
targeted static analysis passed. These remain configuration reads, not provider
connectivity probes. Credential rotation and configuration-change requests are
still unconnected and disabled.

The integration response also provides allowlisted `configurationChecks` for the
selected service. These contain fixed labels and readiness booleans only, never
credential values. Enabled flags are separate from credential presence; SMS
configuration uses the existing provider validator. The UI explicitly states
that configuration readiness is not verified connectivity or delivery. Old checks
are hidden during rechecks. Six backend tests and six Flutter widget tests passed,
including narrow/wide layouts and mixed ready/not-ready states; analysis passed.

### Combined IT checkpoint after 456f7bd

On 2026-11-02, 125 Flutter tests across 21 files and 136 backend tests across
nine files passed together. Backend TypeScript typecheck also passed. This run
covered access/history, sessions and logout, audit navigation/export, health and
incident handoffs, integrations, backup request forms and received sync metadata.
It included preservation of form input on failure, session-change guards,
permission-denial handling, background polling and narrow/wide layouts.

The frontend files were `platform_access_page`, `platform_access_feedback`,
`platform_account_history`, `platform_api_session`, `platform_audit_page`,
`platform_audit`, `platform_dialog_session`, `platform_it_form_session`,
`platform_it_workflow`, `platform_list_refresh`, `platform_logout`,
`platform_sessions_page`, `platform_sessions`, `platform_health`,
`platform_it_dashboard`, `platform_system_health_page`,
`platform_sync_incident_navigation`, `platform_integrations_page`,
`platform_backup_requests`, `platform_sync_register` and
`security_incident_register` (all under `frontend/test`, suffix `_test.dart`).

```bash
cd backend
npm test -- --run tests/platform-audit-export.test.ts tests/platform-audit.test.ts tests/platform-routes.test.ts tests/platform-sessions.test.ts tests/platform-health.test.ts tests/platform-integrations.test.ts tests/security-incidents.test.ts tests/backup-requests.test.ts tests/platform-sync.test.ts
npm run typecheck
```

This was local mocked unit/widget/HTTP coverage, not GitHub CI or production
verification. Browser export tests are documented separately above and were not
part of the 125-test run. Provider connectivity, actual backup/restore execution,
device trust/telemetry and configuration changes remain unverified or unconnected.
The running frontend and API both returned HTTP 200; no server restart, demo
reset, credential change, migration or production deployment was performed.

### Live local IT navigation smoke check

SMTP connection checks are now available to active IT accounts through
`POST /api/platform/integrations/smtp/check` and the Email & SMS gateway panel.
The check uses the existing SMTP verifier (TLS/authentication), never sends mail,
closes the transport and returns only a fixed status and check timestamp.
Checks are limited to once per minute per API process; this is not a distributed
rate limit. Results are displayed in the current page, not persisted as history.
SMTP authentication success does not establish inbox delivery. Missing settings
remain NOT_CONFIGURED, not Connected. Backup provider
connectivity checks are still unconnected. No live SMTP probe was run during
implementation; backend checks use synthetic mocked transports.

The Quran content panel also offers an explicit connection check through
`POST /api/platform/integrations/quran/check`. It uses a fresh existing Quran
client to authenticate and fetch validated chapter metadata, reporting chapter
count and the limited prelive dataset accurately. It does not generate Quran
text, inspect learner records, or certify every verse/audio endpoint. Errors
are sanitized and active IT authorization precedes provider access. The same
per-process one-minute throttle applies. Results are local to the current page;
no live provider probe was executed during implementation.

RodSMS checks now use `POST /api/platform/integrations/sms/check` in the same
panel. The backend performs only `GET /balance` and `GET /sender-ids`, documented
at https://www.rodsms.com/docs (checked 2026-11-02); `sms:read` scope is required.
It returns credits and whether the configured sender ID is approved. Empty
credits or an unapproved sender is DEGRADED, not delivery success. Redirects
are refused and the API key is sent only to the fixed RodSMS API host. Disabled
SMS is not probed; other providers are explicitly unsupported. Active IT checks
and per-process throttling apply. Tests use mocked HTTP; no live SMS was sent.

Snippe read connectivity is available through
`POST /api/platform/integrations/payments/check`. Per the provider documentation
https://docs.snippe.sh/docs/2026-01-25/payments, it reads only
`GET https://api.snippe.sh/v1/payments/balance` with `collection:read` access.
Only status and timestamp reach IT; balances and provider payloads are discarded.
Mock mode skips the network, custom hosts are rejected, and redirects are refused.
This does not verify webhook delivery, payment collection or payouts. No payment
or live provider call was made during implementation; tests use synthetic responses.

On 2026-11-02, an isolated Chromium browser signed in using the saved local IT
demo account and opened all ten IT pages against the running API: Overview,
System Health, Access & Roles, Sessions & Devices, Audit Logs, Security Incidents,
Vulnerabilities & Updates, Backups & Recovery, Offline Sync and Integrations.
All expected page headings appeared, with no failed API GET responses or browser
JavaScript errors observed. Screenshots were captured at 1440 x 1100.

To repeat with a locally installed Playwright module and Chromium:

```bash
cd backend
PLAYWRIGHT_MODULE=/absolute/path/to/playwright-core node scripts/check-it-workflow.mjs --confirm-local-development
```

The script reads the IT account from `~/.afaq/platform-demo/credentials.json`
without logging credentials, and uses the existing frontend on port 8087.
It permits authentication requests but blocks other API writes. Login can create
a normal session and audit entry. Screenshots under `/tmp/afaq-it-inspection`
are local inspection artifacts; do not publish them without checking their content.

This is a navigation smoke check, not a full functional or mobile acceptance test.
It does not submit forms, export files, send messages, execute restores or test
external providers. Visual inspection found that long Overview metric values
such as "Not measured" truncate at this viewport; layout refinement remains.
No demo data was reset and neither running server was restarted.

### Scoped course activity in student tracking

- Admin: student menu > Course activity reads
  `GET /api/admin/students/:id/course-progress`. Active admin, organization and
  branch checks apply before reading progress; the response is not cacheable.
- Superadmin: Learning Oversight > madrasa View includes all-time course activity
  separately from the selected Quran reporting month. Only aggregate counts are
  returned, without learner identities or media links.
- Counts include published, non-unlisted courses and lessons for the learner's
  current programme and account link. Platform totals cover active students.
  Tracked lessons count learner-lesson entries, not distinct lessons institution-wide.
  Completion is learner-reported, not teacher assessment or Quran attainment.
- These are current snapshots, not historical month-end course reports. A course
  becoming unpublished or an account link changing can change the visible totals;
  stored progress is not deleted. The individual view shows the latest five entries.

Focused verification:

```bash
cd backend
npx vitest run tests/admin-student-course-activity.test.ts tests/madrasa-course-activity.test.ts tests/madrasa-learning-coverage.test.ts tests/student-course-summary.test.ts
npx vitest run tests/madrasa-course-activity.integration.test.ts tests/student-management.integration.test.ts
```

Use a local development/test database for integration tests. The aggregate SQL test
rolls back its synthetic fixtures; student management tests remove only their own
synthetic organizations. Flutter widget tests cover the admin dialog and madrasa
detail, including narrow screens. Full browser acceptance is still a separate check.

Admin course-activity browser check (local services must already be running):

```bash
cd backend
PLAYWRIGHT_MODULE=/absolute/path/to/playwright-core node scripts/check-admin-course-activity.mjs --confirm-local-development
node --test scripts/check-admin-course-activity.test.mjs scripts/check-quran-correction-details.test.mjs
```

This creates a temporary synthetic organization, admin, learner and three lesson
entries. It checks that the admin sees only the two published lessons, that reading
does not change progress, and that reopening reads a subsequent synthetic update
without reloading the browser. Browser API writes after login are blocked. Cleanup
removes only this check's fixtures; existing demo accounts and courses are untouched.
It refuses production configuration and requires explicit local confirmation. The
default preview is `http://127.0.0.1:8087/`; `WEB_PREVIEW_URL` may select another
loopback preview. Neither server is restarted. `ACTIVITY_CHECK_SCREENSHOT` optionally
captures the synthetic activity dialog (or the failure screen); no credentials are
logged. The check also resizes to 390 pixels and verifies that Close stays accessible.

The individual course summary labels its scope as all-time/current account.
A connection failure is not shown as zero activity: reopen Course activity to retry.
Widget tests cover failed reads followed by a successful retry with fresh counts.
The open admin dialog remains a read-only snapshot, not a live subscription. This
browser check does not validate teacher/parent navigation or all-role acceptance.

Verified locally with 18 Flutter widget tests, 10 focused backend tests and four
script guard tests passing, plus Flutter analysis and a release web build. The
browser check passed against that release build on temporary port 8088 with the
existing API. The debug preview on 8087 stalled at startup in isolated Chromium;
debug-preview browser acceptance remains unresolved. The original API and preview
were not restarted, and the temporary synthetic fixtures were removed.

### Tracking views after access changes

Shared read-only auto-updates now clear a previous result when its scoped API
returns 404, as they already do for 401, 403 and 409. A removed guardian link or
teacher assignment can legitimately produce 404; it must not leave the old
student profile or course activity visible after that response. Polling then
pauses until the user retries; a successful retry resumes automatic updates.
Temporary service failures retain the previous snapshot with the existing stale
data tooltip and retry automatically. These are polling checks, not immediate
push revocation. Existing editor/dialog guards still defer background updates
while a form is open; server permissions remain authoritative for every request.

Verification from `frontend`:

```bash
flutter test --no-pub test/live_data_test.dart test/scoped_course_activity_refresh_test.dart test/parent_portal_test.dart test/teacher_workspace_test.dart test/automatic_data_updates_test.dart
flutter analyze --no-pub lib/src/live_data.dart test/live_data_test.dart test/scoped_course_activity_refresh_test.dart
```

The new widget regressions use synthetic teacher and parent profiles and mocked
scoped API responses. They cover hiding unavailable course activity without
inventing zero counts, stopping repeat reads, retry recovery, temporary outages,
and preserving unsaved forms. They do not replace real-browser role acceptance
or backend authorization tests. No demo data or running service is changed.
The focused suite above passed all 50 tests; analysis reported no issues.

### Scoped course activity API regression checks

Teacher student profiles now return `Cache-Control: no-store`, matching parent
profiles so sensitive tracking responses are not stored by compliant HTTP caches.
The new API integration suite uses temporary synthetic organizations and exercises
the actual authentication, scope checks and database queries for both roles:

- Only published, listed lessons in the current programme/account are counted.
- Unlinking or changing a learner account does not merge or delete its history.
- Teachers cannot read unassigned classes, other campuses or other organizations.
- Parents cannot read children without their guardian link.
- Removing a teacher assignment or guardian link denies the next profile request.
- Reading activity and hiding unpublished content leave stored progress unchanged.

Run from `backend` against a development/test database, never production:

```bash
npx vitest run tests/scoped-course-activity.integration.test.ts tests/student-course-summary.test.ts tests/admin-student-course-activity.test.ts tests/madrasa-course-activity.integration.test.ts tests/family-workspace.integration.test.ts tests/teacher-workspace.integration.test.ts
```

All 42 tests across these six files passed locally, including 11 new API checks.
Fixtures are removed by organization scope; existing demo courses, assignments and
accounts are untouched. These checks verify backend behaviour, not teacher/parent
browser acceptance. Course completion remains learner activity, not an assessment
or verified Quran achievement. The API and frontend preview were left running.

## Lesson File Upload API (Development Increment)

- `POST /api/courses/lessons/:lessonId/upload?title=...&format=pdf&visibility=LOCKED`
  accepts the raw file body with `Content-Type: application/octet-stream` and the
  existing bearer authentication. Encode query values. Do not send multipart or JSON.
- Allowed formats: PDF, PNG, JPG, MP4, MP3 and WAV. Maximum: 250 MiB for MP4;
  50 MiB for other formats. Both the picker and API enforce these limits.
  The API checks a file signature rather than trusting a supplied filename or MIME type.
- Only a madrasa admin or the course's assigned teacher can upload. Tenant and
  teacher assignment checks run before reading the body and again before saving metadata.
- Files stream to private `LESSON_MEDIA_DIR` storage. Random keys do not contain
  original filenames. Interrupted, oversized, invalid and failed saves remove the new file.
  The existing authenticated media-delivery flow serves accepted resources to authorised users.
- `LOCKED` is the default. Opening media does not record achievement.
- Teacher My Courses now offers `Upload file` inside the selected lesson, next to
  `Add text resource`. Select PDF, PNG/JPG, MP4, MP3 or WAV, set a title and choose
  whether eligible learners may access it (locked by default).
- The dialog retains the selection and title on failure and shows an indeterminate
  uploading state, not a fabricated percentage. It does not automatically retry
  network failures: check the resource list before retrying an uncertain response.
  Upload requests use the existing authenticated client and expire after fifteen minutes.
  The API server allows fifteen minutes to receive a request body; deployment proxies
  must also allow the intended upload size and duration.
- Successful uploads appear immediately in the resource list without a browser refresh.
  They do not automatically launch a player while the upload dialog is closing.
  Select the new resource to preview it. The browser still reads the file into memory;
  this is not a resumable or chunked client upload.
- The file chooser uses Flutter's cross-platform file selector. Native Android/iOS
  picker acceptance still requires device testing; no native build is claimed here.
- Signature validation is not malware scanning or full media decoding. Production
  still needs scanning/quarantine, storage quotas, lifecycle/backup policy and
  resumable large-file uploads. Do not treat this endpoint as production-hardened storage.
## Enrolled learner activation

In Students, a school admin opens the student's actions and chooses **Invite to
activate**, then enters the learner's personally verified email (not a shared
guardian login). On Login, the learner selects **Activate school account**,
enters the private code, chooses a password and signs in with the invited email.
Independent learner registration remains separate. Existing accounts are never
merged by name or email. Reissuing replaces the previous code; codes expire in
24 hours. Activation does not change placement, attendance or historical results.

SMTP uses the existing verified sender settings and the public Flutter site
from `EMAIL_LOGIN_URL`. Only explicit `NODE_ENV=development` with
`EMAIL_MODE=disabled` permits private handoff in the issuing administrator's
dialog. No email is sent in that mode. Never put activation codes in logs.
Test in isolation: `npm run test:platform:staging -- --fresh-install --learner-activation`.
