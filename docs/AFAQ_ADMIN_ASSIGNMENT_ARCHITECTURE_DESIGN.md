# AFAQ LMS — AdminAssignment Schema & Authorization Architecture Design

**Status:** Read-only architecture proposal; implementation is not authorized.

**Evidence basis:** Repository working-tree snapshot inspected on 2026-12-21. The worktree contains extensive pre-existing uncommitted changes, including `backend/prisma/schema.prisma` and authentication files. This document describes that snapshot and does not modify or imply approval of those changes.

## 1. Executive Summary

The current system has one tenant `ADMIN` role, `Organization`, `Branch`, and nullable `User.branchId`, but no persisted `AdminAssignment` model or institution type on `Organization`. The authenticated tenant context contains `orgId` and `branchId`, not an explicit administrator scope. Several ADMIN service queries currently treat a null branch as no branch restriction. This is incompatible with the confirmed policy that a null branch must not confer institution-wide authority.

**Recommended proposal:** add a dedicated, one-to-many `AdminAssignment` history model. Resolve an ADMIN's active assignments from the database for each protected request (or through a request-scoped resolver), validate the complete assignment set, then pass an explicit immutable scope object into services. Never use `User.branchId` to derive ADMIN authority. Preserve existing `ADMIN` and platform roles; do not add institution-specific ADMIN role codes.

The assignment-set invariant is cross-row: an ADMIN in one Organization has either one active `INSTITUTION_WIDE` assignment or one or more active `BRANCH_SPECIFIC` assignments, never both. Use a transaction and a per-user/per-Organization serialization lock for assignment mutations and resolution-sensitive changes; retain revoked rows and append audit events atomically. Exact database-level enforcement depends on the MySQL version and Prisma capabilities, neither of which was established through database access in this read-only task.

## 2. Governance Decisions (Confirmed)

- Each institution has its own Organization. Its institution type is exactly one of `SCHOOL`, `MADRASA`, or `COLLEGE`; AFAQ is the platform provider, not an institution tenant.
- `ADMIN` is the sole institutional administrator role. No `ORG_ADMIN`, `SCHOOL_ADMIN`, or `MADRASA_ADMIN` role codes.
- ADMIN scope is explicitly `INSTITUTION_WIDE` or `BRANCH_SPECIFIC`.
- An ADMIN can have multiple branch-specific assignments in one Organization, or one institution-wide assignment. The two modes cannot coexist for the same ADMIN and Organization.
- Assignments cannot cross Organizations. Revoked assignments are retained for audit.
- `User.branchId = null` is not evidence of institution-wide authority.
- SUPER_ADMIN approves institution-wide and initial ADMIN scope. An institution-wide ADMIN may grant branch-specific assignments within their own Organization. A branch-specific ADMIN cannot self-elevate.
- IT_SECURITY performs technical provisioning and security review, not institutional scope authorization.
- An unassigned or unresolved ADMIN is denied protected institutional operations.
- Accountant authorization remains separate from ADMIN assignment policy.

These decisions govern this design but do not authorize implementation.

## 3. Verified Current-State Findings

### 3.1 Roles and institutional data

- `backend/prisma/schema.prisma`, `UserRole` lines 17–23: tenant roles include `ADMIN`, `ACCOUNTANT`, `TEACHER`, `PARENT`, and `LEARNER`. `PlatformRole` lines 30–34 separately contains `SUPER_ADMIN` and `IT_SECURITY`.
- `Organization` lines 516–561 has tenant-owned relations and status, but the inspected model has no institution-type field. Do not infer an institution type from name or branch state.
- `Branch` lines 564–589 belongs to an Organization. It has a primary key `id`, `orgId`, and a unique `(orgId, name)` constraint, but no declared composite unique `(orgId, id)` in this snapshot.
- `User` lines 591–655 has `orgId`, nullable `branchId`, role, status, and `authVersion`; it declares `@@unique([orgId, id])` at line 650. Its branch relation at line 625 references `Branch.id` alone. No `AdminAssignment` relation or assignment-scope enum was found in the inspected model.
- The current nullable `User.branchId` is a placement field shared across roles, not an approved ADMIN scope representation.

### 3.2 Authentication and authorization

- `backend/src/shared/middleware/authenticate.ts`, `AuthenticatedUser` lines 8–13: request context currently contains `userId`, `orgId`, role, and optional/null `branchId` only. The middleware lines 45–70 validates an active user, active Organization status, session token and auth version, then reloads `branchId` from the database. It does not resolve an ADMIN assignment.
- `backend/src/shared/middleware/require-role.ts`, lines 6–18: role middleware checks role membership only; it does not enforce branch or institution scope.
- `backend/src/modules/admin-panel/student-management.ts`, `scope` lines 43–47: ADMIN access is checked by role and Organization; a branch predicate is included only when `actor.branchId` is truthy. A null branch therefore means an unfiltered branch dimension in this query.
- `backend/src/modules/admin-panel/class-management.ts`, `scope` lines 40–44: it uses the same role/org/conditional branch pattern. Lines 49–52 also allow a teacher in the class branch or a null-branch teacher as an option; this is a separate teacher-assignment behavior and is not proof of ADMIN authority.
- `backend/src/modules/finance/finance.service.ts`, `resolveFinanceBranchScope` lines 162–177: the helper constrains an ACCOUNTANT only when the authenticated user has a non-null branch. It does not resolve ADMIN assignments. Accountant changes must not be inferred from the proposed ADMIN model.
- These examples confirm that role checks and nullable-branch filters are not a centralized assignment policy. They are examples, not an exhaustive inventory of all routes/services.

### 3.3 User creation and onboarding

- `backend/src/modules/users/users.service.ts`, `ensureBranchBelongsToOrg` lines 65–79 checks a supplied branch belongs to the requested Organization. `createUser` lines 123–181 constrains creation to the actor branch when non-null, otherwise accepts an input branch or null, then creates a user with the requested role. It does not create an ADMIN assignment or distinguish ADMIN from other role assignment policy.
- `backend/src/modules/users/users.schemas.ts` (not line-cited here) accepts role and optional branch placement; it has no approved assignment-scope input in the current snapshot.
- `backend/src/modules/platform/platform.school-invitation.ts`, lines 17–43: IT_SECURITY can issue the existing first-admin invitation after application checks; no scope is bound. Lines 46–75 create a disabled `ADMIN` without a branch and record invitation acceptance. This is current behavior, not a compliant assignment lifecycle.
- `backend/src/modules/platform/platform.activation.ts`, lines 21–91: SUPER_ADMIN-authorized activation checks approved/provisioned application, matching accepted ADMIN invitation, an independent recent IT_SECURITY technical review, and activates Organization and user transactionally. It does not create or verify an ADMIN assignment.
- `backend/src/modules/platform/platform.permissions.ts`, lines 3–46: platform permissions are explicit role grants. SUPER_ADMIN has tenant/application and activation functions; IT_SECURITY has technical provisioning/review and security functions. There is no AdminAssignment permission in this snapshot. Do not infer permission for platform actors beyond listed grants.

### 3.4 Audit evidence

- `AuditLog` in `backend/prisma/schema.prisma`, lines 1251–1266, is tenant-scoped and records `orgId`, optional `actorUserId`, action/entity, JSON metadata, IP, and timestamp. This is useful but the model alone does not establish immutability or assignment lifecycle guarantees.
- `PlatformAuditEvent` and `PlatformAccount` are separate platform-side models (`schema.prisma` lines 42–61 and 324–339). Current invitation and activation paths write platform audit events. A future assignment audit design must represent both platform and tenant actors without confusing identity namespaces.

## 4. Proposed Prisma/Data Model (Not Implemented)

### 4.1 `AdminAssignment`

Conceptual fields (names/types are proposals, not existing Prisma fields or approved enum values):

| Field | Purpose |
| --- | --- |
| `id` | Stable assignment identity; never reused. |
| `orgId` | Owning Organization; required. |
| `adminUserId` | Target tenant User; required and must have role `ADMIN` in this Organization. |
| `scope` | Explicit `INSTITUTION_WIDE` or `BRANCH_SPECIFIC`. |
| `branchId` | Required for branch-specific; null for institution-wide. Null is valid only alongside explicit institution-wide scope. |
| `status` | Proposed `ACTIVE` or `REVOKED`; revoked rows remain stored. Do not use this alone to bypass User/Organization status. |
| `grantedAt`, `grantedBy*`, `grantReason` | Grant provenance and rationale. |
| `revokedAt`, `revokedBy*`, `revocationReason` | Revocation provenance and rationale; nullable until revoked. |
| `createdAt`, `updatedAt` | Record timestamps. |

Relationships should bind assignment target to `(orgId, adminUserId)` and branch to the same Organization. `User` already has a candidate key `(orgId,id)`. `Branch` does not currently declare `(orgId,id)` unique, so a composite branch FK would require an additive candidate key and migration. Confirm Prisma/MySQL support and existing data before selecting that constraint. If a composite FK cannot be used safely, retain explicit service validation in every write and add a migration-safe alternative; do not rely only on a global `branchId -> Branch.id` relation.

Recommended checks, subject to provider support:

- `scope = INSTITUTION_WIDE` iff `branchId IS NULL`.
- `scope = BRANCH_SPECIFIC` iff `branchId IS NOT NULL`.
- Target user is an `ADMIN` with `User.orgId = AdminAssignment.orgId`.
- Target branch is owned by the assignment Organization.
- Revoked rows cannot be mutated back into active; regrant creates a new row.

Role equality and cross-row active-mode exclusivity may not be expressible as ordinary FK/CHECK constraints. Enforce them in a single assignment service and transactional workflow even if database constraints are added.

### 4.2 Uniqueness, indexes, concurrency

- Add lookup indexes for `(orgId, adminUserId, status)`, `(orgId, branchId, status)`, and `(adminUserId, status)` as query patterns justify.
- Prevent duplicate active assignment for the same branch and duplicate active institution-wide assignment. A normal unique key over historical rows can prevent legitimate regrant after revocation; account for retained history.
- Enforce the mutual-exclusion rule transactionally by locking the target ADMIN row (or a stable assignment guard row) for the Organization, reading active assignments, validating the requested transition, writing the assignment and audit event, then committing. Retry/translate serialization conflicts safely. The existing application uses Prisma transactions and serializable isolation in onboarding, but that does not automatically enforce this new invariant in unrelated workflows.
- MySQL partial/filtered unique-index availability and the deployed server version were not verified. Do not promise a specific database-only implementation without that compatibility check.

### 4.3 Append-only lifecycle events

Prefer a dedicated conceptual `AdminAssignmentEvent` history, or a carefully governed extension of existing audit systems, with: event id, Organization, assignment id, target ADMIN id, event type, before/after scope and branch, actor kind (`PLATFORM_ACCOUNT` or `TENANT_USER`), actor id, reason, request/correlation id, timestamp, and relevant security metadata. Store no invitation tokens or credentials. Append the event in the same transaction as assignment create/revoke. Deny ordinary update/delete paths for historical events; retention and privileged access policies remain to be approved.

The current tenant `AuditLog` and platform `PlatformAuditEvent` have different actor models. A unified event table is a proposal, not a current capability. If separate logs remain, define a stable cross-log correlation and ensure neither missing actor nor platform actor is silently represented as a tenant user.

## 5. Authorization Resolution Proposal

Resolve scope from persisted active assignments, not JWT `branchId`. Authentication should continue to verify account/session/org state; an ADMIN authorization resolver should then load all active assignments for `(orgId,userId)`, validate the set and attach a request-scoped authorization context. Do not cache across requests unless invalidation and revocation freshness are demonstrated.

```text
resolveAdminContext(userId, orgId):
  user = load user by id AND orgId
  require user exists, role == ADMIN, status == ACTIVE
  require Organization exists and is ACTIVE or otherwise explicitly allowed
  assignments = load ACTIVE AdminAssignment rows by orgId AND adminUserId
  require assignments is non-empty
  require every assignment's orgId == orgId
  require every assignment target is this active ADMIN
  require each assignment's scope/branchId pair is structurally valid
  require every branch-specific branch belongs to orgId
  if any institution-wide row:
    require it is the only active assignment
    return { orgId, mode: INSTITUTION_WIDE, branchIds: ALL_ORG_BRANCHES }
  require all rows are branch-specific and branchIds are distinct/non-empty
  return { orgId, mode: BRANCH_SPECIFIC, branchIds: assignment branch IDs }
```

Any missing, conflicting, malformed, cross-Organization, stale, or unsupported assignment state fails closed with no protected institutional access. `User.branchId = null` is ignored for ADMIN scope. For a requested branch, require it to be in the resolved branch set (or belong to the Organization for institution-wide scope). A list query must apply the effective branch predicate in SQL, not fetch broad data and filter it after retrieval.

Pass an explicit context such as `{ actorUserId, orgId, role: ADMIN, adminScope: { mode, branchIds } }` from the route boundary into services. Keep `requireRole` as a role gate, not a scope check. Service methods should require a scope-bearing context for protected ADMIN operations and should not accept an untrusted branch filter as authorization.

### Example decisions

| Stored active assignments | Result |
| --- | --- |
| None | Deny protected institutional operations. |
| One `INSTITUTION_WIDE`, null branch | Allow Organization-wide operations subject to action permission and resource ownership. |
| Two branch rows for branches in same Organization | Allow only those branches. |
| Institution-wide plus any branch row | Deny and flag integrity conflict. |
| Branch row points to another Organization | Deny and flag integrity/security event. |
| Null `User.branchId`, no assignment | Deny; null is not global scope. |

## 6. Grant and Revocation Authority Matrix

| Actor | Institution-wide grant | Branch-specific grant | Revoke assignment |
| --- | --- | --- | --- |
| SUPER_ADMIN | Confirmed: approves institution-wide and initial ADMIN scope. Exact workflow/service permission is a design dependency. | Initial scope approval is confirmed; ongoing branch grants by SUPER_ADMIN are not separately specified. | Not specified; do not infer. |
| Institution-wide ADMIN | Not authorized to grant broader/institution-wide scope by current decisions. | Confirmed: may grant within own Organization. Must validate target role, Organization, branch ownership, and self-elevation restriction. | Unresolved, including revoking another ADMIN. |
| Branch-specific ADMIN | Cannot self-elevate (confirmed). Granting branch assignments to others is unresolved. | Unresolved whether it may grant to others; no assumed authority. | Unresolved, including self-revocation. |
| IT_SECURITY | No institutional scope authority. | No institutional scope authority. | No institutional scope authority. Technical provisioning/review only. |
| ACCOUNTANT / TEACHER / PARENT / LEARNER | No ADMIN assignment authority established. | No ADMIN assignment authority established. | No ADMIN assignment authority established. |

Do not implement a generic “ADMIN can manage admins” rule. Distinct proposed permissions may be useful (for example, `admin-assignment.institution.approve`, `admin-assignment.branch.grant`, `admin-assignment.revoke`), but these labels are illustrative only and require Product Owner authorization and explicit server-side grants.

## 7. Onboarding Lifecycle Proposal

Current first-admin invitation flow does not bind a scope. The following is a recommended future sequence, not evidence of current compliance:

1. The institutional application/provisioning record captures a proposed Organization and institution type. Institution type remains a separate approved architecture dependency because `Organization` currently has no such field.
2. SUPER_ADMIN explicitly approves the initial ADMIN assignment scope and, for branch-specific scope, the exact Organization-owned branch. Record approval actor, reason and decision before the invitation is issued.
3. Invitation issuance references the approved scope/version or a signed immutable approval record. Scope changes after issuance must invalidate/reissue or be explicitly reapproved; the exact policy remains unresolved.
4. Acceptance creates the tenant ADMIN as currently disabled and creates/records the approved assignment in a transaction. A disabled User and inactive/pending Organization cannot access protected operations even if an assignment row exists.
5. Activation verifies invitation, accepted user, Organization, approved scope and independent technical review. It activates user/Organization and makes the intended assignment effective atomically, with a platform audit event. IT_SECURITY's review is technical and must not substitute for SUPER_ADMIN scope approval.
6. At every protected request, resolve current active assignments from database state. Any assignment conflict or absence denies access.

Do not assume invitation issuance belongs to IT_SECURITY as a settled governance decision just because the current route checks that role. Confirm the operational handoff while preserving the confirmed division between institutional scope approval and technical provisioning/review.

## 8. Assignment Changes, Revocation, and Audit Integrity

For a grant or revoke, a future service should: authenticate actor; authorize the exact action; load current actor assignment and target user; lock/serialize the target ADMIN's assignment set within the Organization; validate tenant and branch ownership; verify the before-state and requested transition; write the new assignment or revocation timestamp/reason; append an audit event; commit; and return the new effective assignment state. Any stale/conflicting state fails closed. Never hard-delete a revoked assignment.

Scope change should be modeled as revoke old assignment(s) plus create new assignment(s), with a single atomic event envelope and explicit before/after state. Whether this requires dual control is unresolved. Cross-Organization reassignment is prohibited; a move between Organizations requires a separately authorized lifecycle that revokes old scope and grants new scope without an interval of ambiguous access.

Audit must distinguish platform approval from tenant-admin grant, retain the target and resource scope, record reason and actor identity, and be queryable by authorized reviewers. Audit failure must roll back the assignment mutation. Define append-only enforcement, retention, export permissions and sensitive-field policy before implementation.

## 9. Service and Data-Scope Integration

Once resolver exists, all protected operations must consume the explicit scope, including:

- Students, guardians and guardian-student relationships.
- Classes, teacher assignment, enrollment and transfers.
- Attendance and learning records.
- Fee structures, invoices, expenses, payments and finance summaries.
- Reports, dashboards, background jobs and CSV/PDF exports.

Every object read/write must be Organization-scoped and, where branch-specific, branch-scoped. For shared guardians, avoid exposing cross-branch identity/contact/link information unless the actor is authorized for every relevant relationship or the response is deliberately minimized. Exports and async jobs must persist the initiating actor and re-resolve current assignment at execution or use an explicitly designed revocation-safe snapshot policy. Frontend navigation is not authorization.

ACCOUNTANT policy is independent. The current finance helper (`finance.service.ts` lines 162–177) scopes only branch-bound accountants and returns a requested branch when the accountant has no branch. Under confirmed policy, `branchId = null` must not make an accountant global. Design and approve a separate explicit accountant assignment/scope model and cardinality before altering finance behavior; do not reuse `AdminAssignment` for accountants.

## 10. Migration and Legacy Compatibility

Use an additive, staged migration only after implementation authorization:

1. Add assignment and audit storage, indexes, and validated ownership relationships without changing existing role values or deleting historical data.
2. Produce a read-only reconciliation inventory of every ADMIN: Organization, `User.branchId`, status, invitation/onboarding evidence, current usage, and any conflicting ownership. Do not infer institution-wide authority from null; do not infer institution type from Organization name.
3. Obtain explicit institutional/authorized governance attestation for each legacy ADMIN's intended scope. Preserve unknown cases as unresolved with no protected operations, per confirmed policy. Restricted legacy access remains a Product Owner decision.
4. Backfill only explicitly reconciled assignment records with provenance linking to the approval/reconciliation evidence. Retain the original user/branch data and all historical records.
5. Deploy resolver and service-scope enforcement behind a controlled cutover only after regression tests and reconciliation gates. Do not allow fallback to legacy null-branch semantics for unresolved ADMINs.
6. Validate counts and assignment invariants, then monitor denial and audit events. Rollback must disable the new path safely or restore the prior application version only if that does not re-enable unrestricted null-branch access; data rollback must not delete audit history.

No database was accessed in this assessment. Existing-data volumes, invalid branch references, server version, migration duration, and exact rollback feasibility are unknown.

## 11. Security Risks and Failure Scenarios

- **Null-scope privilege escalation:** legacy code may interpret null branch as all branches. Block ADMIN protected operations until explicit assignment exists; migrate all ADMIN service predicates.
- **Conflicting assignment rows:** deny, log an integrity event, and require reconciliation rather than choosing the broadest row.
- **Cross-tenant/branch reference:** validate composite ownership in storage where possible and in every write path; test malicious IDs.
- **Race on concurrent grants:** serialize by `(orgId, adminUserId)` and make duplicate/retry outcomes deterministic.
- **Revocation/session staleness:** resolve active assignments on each protected request or establish proven invalidation. Existing `authVersion` and session checks do not themselves represent assignment state.
- **Partial mutation/audit failure:** assignment and event must commit atomically.
- **Route/service bypass:** role-only middleware or a service invoked by another route must not bypass scope-bearing authorization.
- **Export/background leakage:** apply scope before materialization and at job execution; never rely on UI filters.
- **Guardian cross-branch exposure:** model the resource relationship explicitly and minimize details where authorization is partial.
- **Platform/institution separation:** platform actors must use `PlatformContext` and explicit platform permissions; never adapt tenant ADMIN context into platform authority.

## 12. Confirmed Decisions vs. Unresolved Decisions

### Confirmed

All decisions listed in section 2. In particular, unassigned/unresolved ADMINs have no protected institutional access, and null branch never grants global authority.

### Explicitly unresolved — retain for Product Owner

- Whether branch-specific ADMIN can grant assignments to other users.
- Whether institution-wide ADMIN can revoke another ADMIN's assignment.
- Whether ADMIN can revoke their own assignment.
- Dual-control requirements for institution-wide scope changes.
- Who can suspend/reactivate tenant ADMIN accounts.
- How to change initial scope after invitation issuance.
- Whether SUPER_ADMIN can disable/restore IT_SECURITY accounts.
- Whether/how restricted access is available to unresolved legacy ADMINs. This does not override the confirmed denial of protected operations.
- Accountant assignment cardinality and scope.

## 13. Dependencies and Recommended Future Sequence

1. **Governance/data prerequisites:** approve institution-type persistence and its classification process; resolve remaining grant/revoke and account lifecycle policies; define accountant scope separately.
2. **Schema and audit:** implement the additive assignment/event models and ownership/uniqueness constraints after confirming Prisma/MySQL support and migration preconditions.
3. **Authorization core:** implement assignment resolver, actor context, conflict denial, and centralized grant/revoke service; test serializable/concurrent transitions.
4. **Onboarding:** bind SUPER_ADMIN scope approval to invitation, acceptance, activation, and immutable audit lineage; clarify IT_SECURITY operational handoffs.
5. **Service migration:** convert every protected route/service/report/export/background operation to explicit scope; remove ADMIN reliance on `User.branchId`.
6. **Legacy reconciliation and rollout:** obtain explicit assignments, deny unresolved protected access, run isolated regression/security verification, then cut over with monitoring and rollback controls.

## 14. Verification Limitations

- This was a source-only, read-only architecture review. No tests, database commands, migrations, provider calls, deployment operations, or production access were performed.
- Evidence references the current working-tree snapshot, which contains extensive pre-existing user changes, including uncommitted schema, authentication, route, service and test modifications. No such changes were edited as part of this document.
- The cited service examples demonstrate concrete gaps but do not claim an exhaustive endpoint-by-endpoint inventory.
- MySQL server/version, database constraints as deployed, migration state, production configuration and existing tenant data were not inspected. Composite FK/CHECK/index capabilities and rollout safety must be verified before implementation.
- This design does not claim any authorization issue is fixed and does not authorize implementation.
