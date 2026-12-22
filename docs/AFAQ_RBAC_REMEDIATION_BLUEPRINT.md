# AFAQ RBAC Remediation Blueprint

Last updated: `2026-12-21`

This is a documentation-only record of the Phase 02 deep verification and Phase
03–05 governance-aligned remediation design, with Phase 08–14 governance
reconciliation. Governance approval is not implementation authorization. The
current source tree contains uncommitted changes; the findings
below refer to the source snapshot inspected during the audit, not a guarantee
about the committed baseline.

Related access catalogue: [RBAC Matrix](../RBAC_MATRIX.md).

## 1. Final Role Catalogue

| Role | Confirmed responsibility | Scope rule |
| --- | --- | --- |
| `SUPER_ADMIN` | Educational and institutional platform functions, including curriculum, school/madrasa management, user management, learning insights and related platform operations. | Platform governance scope. Does not automatically receive every technical permission. |
| `IT_SECURITY` | Technical administration, infrastructure, security controls, technical monitoring and system-level security. | Platform technical/security scope. No assumed authority over normal education, finance or institutional operations. |
| `ADMIN` | The single institutional administrator role. Its operating context may be a school, madrasa or college. | Must have an explicit `INSTITUTION_WIDE` or `BRANCH_SPECIFIC` assignment. These are confirmed policy labels, not existing persisted enum values. A nullable `branchId` alone never grants institution-wide authority. |
| `ACCOUNTANT` | Assigned financial operations. | Requires a valid institutional assignment; null `branchId` never implies organization-wide finance access. Cannot change own role or assignment. |
| `TEACHER` | Existing teaching duties. | Existing class/teaching assignment scope. |
| `PARENT` | Existing family portal duties. | Own linked children only. |
| `LEARNER` | Existing learner duties. | Own learner identity and records only. |

Do not introduce `ORG_ADMIN`, `SCHOOL_ADMIN` or `MADRASA_ADMIN` role codes.
The latter two describe the operating context of `ADMIN`, not separate role
identities.

## 2. Role and Institutional Context

Authorization is the intersection of:

1. Authenticated role identity.
2. Active organization/institution assignment.
3. Institution type, where applicable.
4. Explicit ADMIN assignment scope and branch target where applicable.
5. The action's explicit permission and resource ownership.

Every tenant data query must retain `orgId` scope. An administrator assigned to
one institution or branch cannot access another one through a missing filter,
caller-supplied branch ID, export, nested relation or alternate endpoint.
`ADMIN` preview remains read-only and cannot bypass this scope.

### Confirmed current-model gap

The inspected Prisma model has one tenant `UserRole.ADMIN`, one tenant
`ACCOUNTANT`, and separate platform roles. `User` has `orgId` and nullable
`branchId`; `Organization` has no confirmed institution-type field in the
inspected schema. Thus current fields alone do not establish whether a null-
branch `ADMIN` is a school-wide administrator or a madrasa administrator, nor
how madrasa-level accountant assignment is represented when not branch-based.
Do not solve this by renaming roles or assuming null means global.

Options for Product Owner and architecture approval (not implemented):

- Establish an authoritative institution-type and administrator-scope source
  in existing onboarding/tenant data if one exists and is verified.
- Otherwise approve an explicit institutional assignment representation,
  including branch/madrasa scope, lifecycle and audit requirements.
- Until context is resolved, fail closed for sensitive operations whose scope
  cannot be established; preserve only explicitly verified existing access.

Do not silently rename persisted roles or alter Prisma schema under this
blueprint.

## 10. Phase 08 Institutional Architecture Decision Record

Status: Product Owner decisions confirmed; technical representation remains a
recommendation and has not been implemented.

### Confirmed decisions

- Every institution using AFAQ LMS has a separate `Organization` tenant. One
  Organization represents exactly one institution and exactly one type:
  `SCHOOL`, `MADRASA` or `COLLEGE`.
- Independent institutions must not share an Organization or mix institution
  types. AFAQ is the LMS provider and platform governance owner, not an
  institution tenant.
- Existing `Organization -> Branch` is the hierarchy starting point. Branches,
  campuses or units belong to their Organization where required; not every
  madrasa or college is assumed to require branches.
- Preserve tenant roles `ADMIN`, `TEACHER`, `ACCOUNTANT`, `PARENT`, `LEARNER`
  and platform roles `SUPER_ADMIN`, `IT_SECURITY`. Do not add `ORG_ADMIN`,
  `SCHOOL_ADMIN` or `MADRASA_ADMIN` role codes.
- Institution type plus explicit assignment and permissions determine the
  institutional meaning of ADMIN. A null `branchId` is not proof of
  organization-wide authority.
- Role dashboard templates remain shared. Institution type and authorized
  modules configure navigation, widgets and capabilities; backend checks remain
  authoritative.

### Current Prisma compatibility

The inspected schema has `Organization`, `Branch`, `User`, platform accounts,
students and classes, but no Organization institution-type field and no
`SCHOOL`/`MADRASA`/`COLLEGE` enum. `User` stores `orgId`, nullable `branchId`
and one `UserRole`; the schema does not define an institutional assignment
record. Therefore the current model cannot establish an institution's type or
distinguish a branchless institutional assignment from an unassigned account.
See `backend/prisma/schema.prisma:17-34,42-62,99-124,516-625`.

`TenantApplication.schoolName` and platform madrasa-directory naming are
different vocabulary, not an authoritative type discriminator. Do not classify
or migrate any existing organization by its name, requested code, current
branch count or nullable user branch. See
`backend/prisma/schema.prisma:99-124` and
`backend/src/modules/platform/platform.service.ts:65-76`.

The platform account model is separate from tenant `User`, consistent with
AFAQ being the provider rather than a tenant institution. Existing tenant
records already reference `orgId`; this supports one-Organization-per-tenant
isolation as a starting point, but does not prove that current organizations
have the correct future institution type.

### Proposed context model — not a schema decision

1. Keep one `Organization` row per institution and add an authoritative,
   required institution-type value only after approving backfill rules.
2. Keep `Branch` as an optional child structure. A branch/campus/unit must
   belong to the same Organization as its user and records. Whether to model
   campus/unit as Branch or a more specific entity depends on approved product
   requirements.
3. Resolve an authenticated tenant context from role, Organization, type,
   explicit institutional assignment, branch/unit assignment and action
   permission. Do not encode institution type as a role or infer institution
   scope from null `branchId`.
4. Use the confirmed dedicated one-to-many `AdminAssignment` architecture.
   Permit multiple branch-specific assignments in one Organization or one
   institution-wide assignment, but never both modes concurrently for the
   same ADMIN in that Organization. Keep revoked rows for audit. This is an
   approved model direction; exact fields, constraints and migration design
   remain proposed until separately reviewed and authorized.
5. Keep ACCOUNTANT financial assignments explicit. School accountants require
   branch assignments under the confirmed policy. Madrasa/college scope and
   whether an accountant may serve multiple branches require the open decisions
   below. Null branch alone never grants broad financial access.
6. Keep TEACHER access tied to assigned classes/teaching responsibilities;
   PARENT access tied to verified guardian-child links; and LEARNER ownership
   tied to its institution/student link or approved independent-learning
   model. Preserve org checks in all paths.

### Role and institution responsibility matrix

| Role | SCHOOL | MADRASA | COLLEGE | Scope invariant |
| --- | --- | --- | --- | --- |
| `ADMIN` | Institutional administration; branch/campus administration where explicitly assigned | Madrasa administration; unit scope only if required and assigned | Institutional administration; campus scope where explicitly assigned | One role code; one authorized Organization; explicit institution or unit scope |
| `TEACHER` | Assigned classes, teaching, attendance and assessment | Assigned classes/halaqa-equivalent, Qur'an and teaching records | Assigned classes/courses and teaching records | Organization and assigned class/teaching scope |
| `ACCOUNTANT` | Finance for assigned school branch(es) | Finance only for explicitly approved madrasa assignment | Finance only for explicitly approved college assignment | No self-assignment; no null-branch implied global access |
| `PARENT` | Own verified linked children | Own verified linked children | Own verified linked children | Organization plus guardian-child relationship |
| `LEARNER` | Own student/learning identity | Own student/learning identity | Own student/learning identity | Organization plus owned student record, or explicitly approved independent learner ownership |
| `SUPER_ADMIN` | AFAQ educational/institutional platform governance | Same | Same | Platform scope; explicit permissions, not tenant impersonation by default |
| `IT_SECURITY` | AFAQ technical/security governance | Same | Same | Platform technical scope; no assumed educational/finance authority |

This records confirmed responsibility boundaries, not a grant for every listed
workflow. Existing modules must be checked before declaring an institution-role
cell implemented.

### Dashboard configuration implications

Retain one role dashboard template and shared workspace shell per role. A
server-authorized configuration should select enabled modules/widgets using
institution type, role, explicit assignment and permissions. The Flutter UI may
hide unavailable modules for clarity but cannot grant access; each API must
revalidate the same context and resource scope. Avoid institution-specific
copies of the dashboard template. College modules or institution features not
currently represented in the product remain future work, not implicit enabled
features.

### Migration and compatibility risks

- Existing organizations cannot be classified from current schema evidence.
  Product/business records must be reviewed through an authoritative source;
  no automatic type assignment is approved.
- Existing branchless ADMIN/ACCOUNTANT rows are ambiguous. Do not silently
  convert them to institution-wide scope or assign them to a branch.
- A non-null Organization type and explicit assignment representation likely
  require additive schema/migration work, staged backfill, validation and
  rollback planning. No migration has been generated or approved.
- Many services and reports depend on `orgId`; preserving Organization IDs and
  tenant relationships is essential. Splitting or merging Organizations would
  risk student, guardian, finance, learning and historical-report ownership.
- `Branch` is optional as an institutional concept but current `Student` and
  `Class` records require `branchId`. A branchless madrasa/college workflow
  therefore needs a product decision and compatibility design; do not create
  synthetic branches without approval.

### Recommended implementation sequence

1. Approve authoritative legacy institution classification and who may attest
   it; inventory existing organizations without inferring types.
2. Approve branch/campus requirements per institution type, legacy-account
   handling, and accountant scope. Phase 13 confirms ADMIN assignment
   cardinality, Super Admin institution-wide approval, first-admin scope
   approval, and institution-wide ADMIN branch-grant authority.
3. Design additive schema and migration/backfill/rollback; validate composite
   tenant/unit constraints against existing data before any migration.
4. Implement server-side context resolution and enforce it in routes/services,
   finance/reports/exports and resource ownership checks; add isolated
   regression tests before UI changes.
5. Expose authorized module configuration and adapt the existing role
   dashboards/navigation/widgets without duplicating templates.
6. Verify each institution-role combination and legacy tenant behavior in an
   isolated environment. Production migration/deployment remains a separately
   approved activity.

### Remaining Product Owner decisions

1. What authoritative records classify existing Organizations, and who approves
   each classification?
2. Which institution types require Branch, campus or unit records? Can a school
   or college be managed at institution level without branches, despite current
   student/class branch requirements?
3. Can a school accountant be assigned multiple branches? What exact assignment
   granularity applies to madrasa and college accountants?
4. Are independent learners attached to an Organization, or is there an
   approved platform-level independent learning tenant/context?
5. Which module availability is a platform-wide default versus an
   institution-specific entitlement or feature flag, and who approves it?
6. What are the permitted cross-branch guardian relationship and reporting
   behaviors?

No implementation is approved by this ADR. No source, Prisma schema, migration,
database, test, deployment or production configuration changes were made for
Phase 08.

## 11. Phase 10 ADMIN Assignment Scope Policy

Status: the assignment architecture and confirmed subset of authority
decisions are recorded in Phase 13. Persistence details remain technical
design until implementation is separately authorized. The scope labels are
not existing Prisma enum values in the inspected schema.

### Confirmed policy and role matrix

`ADMIN` remains one role identity. Every active institutional ADMIN must have
an explicit assignment in exactly one authorized Organization context for the
request being evaluated:

| ADMIN assignment scope | Authorized data boundary | Branch rule |
| --- | --- | --- |
| `INSTITUTION_WIDE` | The assigned Organization and all branches belonging to it | Assignment is explicit; `branchId = null` is not proof of this scope. |
| `BRANCH_SPECIFIC` | The assigned Organization and exactly the assigned branch | A branch ID is mandatory and must resolve to a branch owned by the assigned Organization. |

All other roles retain the role and relationship scopes in Sections 1–4.
Platform roles remain separate. The ADMIN scope does not itself grant a
permission absent from the approved role/permission policy, and it never
crosses Organization boundaries.

### Confirmed assignment architecture and proposed persistence details

Use the confirmed dedicated one-to-many `AdminAssignment` model, separate from
legacy nullable `User.branchId`. Multiple `BRANCH_SPECIFIC` rows may exist for
one ADMIN in one Organization; one `INSTITUTION_WIDE` row may exist instead;
the two active modes cannot coexist in that Organization. No assignment may
cross Organizations, and revoked assignments remain available for audit.

Proposed persistence details for architecture review include an assignment ID,
`userId`, `orgId`, explicit scope kind, optional `branchId`, lifecycle/effective
state, grant/revoke actor IDs, timestamps and reason/reference. Enforce that
the user and assignment share an Organization; `BRANCH_SPECIFIC` must point to
a branch in it, while `INSTITUTION_WIDE` has no branch target. Exact Prisma
fields, database constraints and additive migration strategy remain proposed.

Do not treat `User.branchId = null` as an assignment record. During transition,
it may remain for compatibility with existing non-ADMIN workflows, but ADMIN
authorization must resolve from the explicit assignment source. Do not silently
backfill scope from a null or non-null legacy value.

### Assignment lifecycle and coexistence

Confirmed authority: `SUPER_ADMIN` approves institution-wide assignments and
the initial ADMIN scope during onboarding. An institution-wide ADMIN may grant
branch-specific assignments only within its Organization. A branch-specific
ADMIN cannot grant themselves broader authority. `IT_SECURITY` performs
technical provisioning/security review, not institutional scope authorization.
Self-escalation is prohibited.

Recommended lifecycle controls: validate Organization and branch ownership;
serialize transitions; retain revoked rows; stop using revoked scope on the
next protected request; and atomically record actor, target, Organization,
prior/new scope and branches, action, reason, timestamp and outcome. Exact
permissions, approval flow and audit fields remain design details. Whether a
branch-specific ADMIN may grant assignments to another user, whether an
institution-wide ADMIN may revoke another ADMIN, and self-revocation rules
remain unresolved.

An institution-wide assignment and branch-specific assignments cannot coexist
for the same ADMIN in the same Organization. Different ADMINs with different
scopes may coexist. Their effective boundaries are the intersection of
assignment and permission: institution-wide covers its Organization;
branch-specific covers only assigned branches. A caller-supplied ID cannot
widen scope. Branch-specific ADMIN assignment grants to other users and
institution-wide ADMIN revocation powers remain unresolved; no broader staff
authority is inferred from role or scope alone.

### Authorization resolution and resource effects

Proposed server resolution for every protected operation:

1. Authenticate the active user and resolve a current, non-revoked ADMIN
   assignment from authoritative persisted data; do not trust a branch ID in
   a client request or stale token as the scope grant.
2. Require the assignment's `orgId` to match the authenticated tenant and the
   target resource's Organization.
3. For `INSTITUTION_WIDE`, constrain reads and writes to that Organization and
   all of its branches. For `BRANCH_SPECIFIC`, always add the assigned branch
   to the query/mutation predicate. A caller-supplied branch may narrow scope,
   never widen it.
4. Validate ownership of every referenced or nested resource and apply the
   same scope on list, detail, create, update, delete, aggregate, export and
   background/retry paths. Return a non-leaking not-found/forbidden response
   according to the existing API contract.
5. For a missing, inactive, malformed, or ambiguous assignment, deny protected
   institutional operations until an authoritative assignment is resolved.

Impact by domain:

- Students and classes: institution-wide ADMIN can access all branches in the
  Organization; branch-specific ADMIN only records in the assigned branch.
  Student/class branch consistency remains a separate invariant.
- Guardians: scope through authorized student-guardian relationships. A
  branch-specific ADMIN must not learn unrelated cross-branch student links or
  guardian details just because the guardian record is shared. Cross-branch
  edits need explicit authority and carefully scoped response fields.
- Teachers and assignments: institution-wide ADMIN can act across its
  Organization where permissions allow; branch-specific ADMIN can only manage
  staff/teaching assignments whose relevant branch is the assigned branch.
  Existing unscoped teacher option queries need review for null-branch users.
- Attendance: constrain classes, learners, registers, histories, summaries and
  corrections identically; preserve existing teacher assignment restrictions.
- Finance and payments: constrain fee structures, invoices, payments, expenses,
  refunds/voids, summaries and reconciliation to the ADMIN assignment. Payment
  idempotency is orthogonal and must preserve invoice ownership/scope.
- Reports and exports: apply identical scope before aggregation and before
  file generation; report filters and export IDs cannot select another branch.
- Other operations: announcements, inquiries, dashboard summaries, user
  directories, curriculum adoption and audit views need endpoint-by-endpoint
  scope review; the ADMIN role check alone is insufficient.

### Current implementation evidence and confirmed gap

The inspected schema has one `User.role` and `orgId`, with nullable `branchId`;
there is no persisted ADMIN scope assignment. The authenticated request context
returns `role`, `orgId`, and the current `branchId`, but no explicit scope kind.
The user-create service uses a non-null actor branch to restrict creation, but
when actor branch is null it accepts a requested in-Organization branch or
null. First-admin invitation acceptance creates an ADMIN without a branch
assignment. Admin student/class management adds a branch predicate only when
`actor.branchId` is truthy. Finance scope currently restricts a branch-bound
ACCOUNTANT, but not ADMIN. Report scope applies branch restrictions to TEACHER,
not ADMIN. These patterns cannot safely implement the confirmed two-scope
policy and must be replaced/centralized before the policy is considered
enforced.

Evidence in the inspected source snapshot:

- `backend/prisma/schema.prisma:17-34,516-625` — single tenant `ADMIN`,
  separate platform roles, Organization/Branch/User structure, nullable user
  `branchId`, and no explicit assignment scope model.
- `backend/src/shared/middleware/authenticate.ts:8-13,21-29,45-70` — request
  and token context expose role/org/branch; middleware reloads branch from User
  but does not resolve explicit ADMIN scope.
- `backend/src/modules/users/users.routes.ts:17-35` and
  `backend/src/modules/users/users.controller.ts:6-19` — authenticated ADMIN
  user list/create endpoints pass only org and nullable branch into the service.
- `backend/src/modules/users/users.service.ts:123-180` — create-user branch
  decision is driven by nullable `actorBranchId`.
- `backend/src/modules/platform/platform.school-invitation.ts:46-75` — the
  first ADMIN is created without an explicit scope/branch field.
- `backend/src/modules/admin-panel/student-management.ts:43-47` and
  `backend/src/modules/admin-panel/class-management.ts:40-44` — resource scope
  adds a branch predicate only when `branchId` is non-null.
- `backend/src/modules/finance/finance.service.ts:162-177` — current finance
  branch resolver scopes branch-bound ACCOUNTANT but not ADMIN.
- `backend/src/modules/reports/reports.service.ts:95-129` — report scope
  handles teacher branch, optional requested branch and class, but not ADMIN
  assignment scope.

### Legacy-account risks, tests, and sequence

Existing null-branch ADMIN accounts are ambiguous: they may have been intended
to be institution-wide, may be pending first-admin onboarding, or may reflect
old account creation behavior. Do not auto-classify them as
`INSTITUTION_WIDE`. Do not infer that a non-null branch proves a valid
`BRANCH_SPECIFIC` grant either. Inventory and obtain authoritative owner
attestation; until resolved, recommended handling is fail-closed for protected
institutional operations rather than silently broadening access. Any
restricted access outside protected operations requires Product Owner
approval. Preserve IDs and historical records; any backfill needs a separately
approved, reviewable, reversible migration design.

Required isolated regression coverage (disposable test database only):

- Institution-wide ADMIN can read and perform explicitly permitted writes in
  two branches of its Organization, but cannot access another Organization.
- Branch-specific ADMIN can read/write only its assigned branch; same-tenant
  foreign-branch IDs, nested resources, caller-supplied filters and exports are
  denied or safely absent.
- Missing/null/mismatched branch assignments never become institution-wide;
  malformed, revoked, stale, cross-tenant and ambiguous assignment contexts
  fail closed.
- Both ADMIN scopes receive consistent enforcement across students, classes,
  guardians/links, teachers/assignments, attendance, finance/payments,
  reports/exports, dashboard aggregates and other discovered ADMIN routes.
- Assignment create/change/revoke validates actor authority, branch ownership,
  prevents self-escalation, records before/after audit data, and takes effect
  for subsequent requests/session behavior as specified.
- Institution-wide and branch-specific ADMINs coexist without one branch admin
  changing or observing another branch's data.
- Existing first-admin invitation/activation cannot produce an active ADMIN
  with implicit scope; test approved onboarding behavior once decided.

Recommended order: (1) resolve remaining grant-to-other-user, revocation,
dual-control and unresolved-account decisions; (2) define the authoritative
assignment model and additive migration/backfill rehearsal; (3) centralize
server-side scope resolution and pass actor context, not only `orgId`, into
services; (4) enforce scope on every read/write/export/aggregate path and
assignment-management flow; (5) run isolated regression and cross-tenant tests;
(6) connect UI assignment visibility if required;
(7) separately approve production rollout. No implementation or migration is
authorized by this policy record.

### Remaining Product Owner decisions

1. Whether a branch-specific ADMIN may grant branch assignments to other users;
   the confirmed prohibition is self-escalation.
2. Whether an institution-wide ADMIN may revoke another ADMIN's assignment,
   and whether an ADMIN may revoke their own assignment.
3. Whether dual control or notification is required for scope changes.
4. Who may suspend/reactivate tenant ADMIN accounts and the revalidation
   required on reactivation.
5. How first-admin scope changes after invitation issuance are approved and
   whether the invitation must be replaced.
6. Whether SUPER_ADMIN's current ability to disable/restore IT_SECURITY
   accounts should remain or require additional separation of duties.
7. Whether unresolved legacy ADMINs may access restricted non-protected
   functions while scope is being reviewed.
8. Accountant assignment cardinality and scope, including madrasa/college
   financial contexts.
9. Does a branch-specific ADMIN see institution-level dashboards or aggregate
   totals, and if so which aggregates are safe and explicitly permitted?
10. What are exact audit retention, reason, notification, session invalidation,
   and recovery requirements for assignment changes/revocation?

### Phase 13 authority closure

The following approved authorities supersede the earlier open questions about
initial scope and assignment cardinality. Permission identifiers shown as
`proposed` are not current repository permissions.

| Action | Confirmed authority | Scope / required control | Current status |
| --- | --- | --- | --- |
| Create/review institution application | `SUPER_ADMIN` (`tenant.application.create`, `tenant.application.review`) | Platform application workflow; independent review is required | Existing platform permissions and review flow. |
| Technical provisioning and security review | `IT_SECURITY` (`tenant.provisioning.create`, `tenant.technical-review.create`) | Approved institution handoff; technical only | Existing. |
| First-admin invitation delivery | Existing route is `IT_SECURITY`-gated; final delivery authority remains distinct from scope approval | `SUPER_ADMIN` approves initial scope; invitation must bind to that approved Organization and scope | Current route lacks scope binding; delivery permission/ownership remains a policy question. |
| Activate Organization and first ADMIN | `SUPER_ADMIN` (`tenant.activation.approve`) after IT technical review | Must require valid, approved assignment before protected access | Activation exists; assignment check is missing. |
| Grant institution-wide ADMIN | `SUPER_ADMIN` | One Organization; explicit scope approval. Proposed permission: `tenant.admin-assignment.institution-wide.approve` | Policy confirmed; no assignment endpoint/model exists. |
| Grant branch-specific ADMIN | Institution-wide ADMIN | Own Organization only; branch ownership checked. Proposed permission: `tenant.admin-assignment.branch.grant` | Policy confirmed; no assignment endpoint/model exists. |
| Branch ADMIN grants self broader scope | Prohibited | No self-escalation | Confirmed prohibition. |
| Change, revoke, suspend or reactivate ADMIN | Not fully settled | Preserve history and deny protected access when assignment is absent/unresolved | See unresolved items above. |
| Platform audit review/export | `IT_SECURITY` under `platform.audit.read` / `platform.audit.export` | Platform audit scope | Existing. Tenant assignment audit access remains to be designed. |

Current `SUPER_ADMIN` grants also include `platform.account.disable.it` and
`platform.account.restore.it`; Phase 13 does not settle whether these remain
appropriate. See the explicit open question above. This matrix records
governance decisions and current evidence, not authorization implemented by
this document. Phase 13 closes authority only for institution-wide approval,
initial scope approval, institution-wide ADMIN branch grants and the
self-escalation prohibition; it does not silently decide revocation, dual
control, suspension, or unrelated staff-management permissions.

Phases 10–14 are governance/documentation records only. They do not authorize
implementation. No application source, Prisma schema, migration, database,
tests, deployment or production operations were changed or performed for this
reconciliation.

## 3. Responsibility and Permission Boundaries

| Permission area | `SUPER_ADMIN` | `IT_SECURITY` | `ADMIN` | `ACCOUNTANT` |
| --- | --- | --- | --- | --- |
| Curriculum and educational governance | Confirmed platform responsibility | No assumed authority | Only within explicitly authorized institution context where applicable | No assumed authority |
| School/madrasa/college management and learning insights | Confirmed platform responsibility | No assumed authority | Own authorized institution context | No assumed authority |
| Infrastructure, technical monitoring and system security | Not automatic; explicit grant required | Confirmed technical/security responsibility | No assumed authority | No assumed authority |
| Student, guardian and class governance | Platform-level institutional governance as explicitly permitted | No assumed authority | Own authorized school, madrasa or college institution/unit context | No governance authority |
| Accountant assignment | Platform-level user management is confirmed; exact workflow and limits require policy | No assumed authority | Create/assign/reassign/remove only within own authorized institution and assignment scope | Cannot self-assign or change own role/scope |
| Invoices, payments, expenses and finance reports | Platform oversight only where explicitly permitted | No normal finance authority | Authorized institutional finance oversight/operations | Assigned institutional finance scope only |
| Technical audit/session/health controls | No automatic full technical grant | Technical/security permissions as explicitly mapped | No system-wide technical authority | No system-wide technical authority |

This table records responsibility boundaries, not an unapproved exhaustive
permission grant. Each route/action still needs an explicit permission mapping.

### Current platform grants needing governance review

The inspected `platform.permissions.ts` grants `platform.account.disable.it`
and `platform.account.restore.it` to `SUPER_ADMIN`, while `IT_SECURITY` has
`tenant.provisioning.create` as well as technical review/inspection permissions.
First school-admin invitation delivery is IT-gated. These are confirmed source
facts, not confirmed final policy. Product Owner must decide account-control
separation, provisioning ownership and invitation ownership before changing
grants. Do not assume either role inherits the other's duties.

## 4. Accountant Assignment and Financial Isolation

- Every accountant must resolve to an active valid institution and financial
  scope. School accountants require assigned branch scope. Madrasa and college
  accountant scope must be explicitly represented according to approved
  institution requirements.
- `branchId = null` alone is never an organization-wide finance grant. If no
  valid scope can be resolved, deny finance reads and writes until assignment
  is corrected.
- An `ADMIN` may manage accountant assignments only within its authorized
  institution and assignment scope. School assignments are branch-bound;
  madrasa and college assignment granularity remains subject to approved
  financial operating requirements.
- Accountants may not modify their own role or assignment. Assignment changes
  are authorized, auditable, and should record actor, target, previous/new
  scope, action, time, reason and result.
- Finance lists, details, invoice/payment initiation, receipts, expenses,
  reconciliation, summaries, CSV and PDF exports all use the same effective
  assignment scope.
- Null-branch/shared fee structures require an explicit shared-resource policy;
  they must not make other branch financial records visible.

The current user-creation API accepts `ACCOUNTANT` and an optional branch.
Branch-bound actors are constrained in the inspected create path, but an
unscoped actor can create a branch-null accountant. The inspected user routes
do not establish a dedicated reassignment/removal lifecycle. These remain
implementation gaps; this document does not add those workflows.

## 5. Preserved Audit Findings

### Branch authorization — confirmed

Authentication loads the current account branch, but service scope is
inconsistent. The general student, guardian, class, finance, report and export
paths do not uniformly enforce actor branch scope. Some newer admin-management
paths already apply branch filters; they do not secure alternate general APIs.
The finding remains confirmed and expands to the accountant-null denial rule.

Relevant source areas include:

- `backend/src/shared/middleware/authenticate.ts`
- `backend/src/modules/students/{students.routes.ts,students.controller.ts,students.service.ts}`
- `backend/src/modules/classes/{classes.routes.ts,classes.controller.ts,classes.service.ts}`
- `backend/src/modules/finance/{finance.routes.ts,finance.service.ts}`
- `backend/src/modules/payments/{payments.routes.ts,payments.service.ts}`
- `backend/src/modules/reports/{reports.routes.ts,reports.controller.ts,reports.service.ts}`
- `backend/src/modules/admin-panel/{admin-panel.routes.ts,admin-panel.service.ts,student-management.ts,class-management.ts}`
- `backend/src/modules/users/{users.routes.ts,users.controller.ts,users.service.ts,users.schemas.ts}`

Recommended design: central actor-aware scope resolution; pass actor context
through controllers/services; apply the resulting scope to reads, writes,
counts, nested resources and exports. Preserve organization-wide `ADMIN`
capabilities only when the account’s institutional context explicitly grants
them. Shared guardians remain relationship-scoped; cross-branch details or
changes require explicit authorization.

### Payment idempotency — confirmed

Each payment initiation currently makes a new internal pending payment and
random request ID. There is no durable client idempotency key/payload hash or
invoice-level reservation preventing concurrent attempts. Existing provider
requests send an idempotency header, but a new application request generates a
new key. Do not claim duplicate external charges without provider evidence.

The design remains: durable per-request idempotency, payload-hash conflict
handling, invoice-level concurrency/reservation, persisted provider request
identity, short DB transactions, and no database lock held during provider
network calls. Uncertain provider outcomes remain recoverable/reviewable;
webhooks must correlate before reference persistence and deduplicate safely.
Provider idempotency and lookup guarantees require current documentation and
sandbox verification.

Governance impact: authorize and scope the accountant before invoice access or
provider dispatch. This does not alter payment idempotency or settlement rules.

### Student/class branch integrity — confirmed

Student create/update independently validate branch and class organization
membership without proving equality. Enrollment creation checks same-branch
membership. Preserve invariant:

`student.branchId === class.branchId` whenever a current class is assigned.

Validate the effective branch/class pair atomically on all assignment and
transfer paths. A composite DB constraint remains an optional defense-in-depth
design, subject to Prisma/MariaDB validation and reviewed existing-data cleanup.
Do not bind historical enrollments to a student's mutable current branch in a
way that breaks legitimate transfer history.

Governance impact: perform these checks inside the administrator's authorized
institutional scope. The single `ADMIN` role does not imply cross-branch
transfer authority.

## 6. Phased Remediation Sequence

### Phase A — Authorization and institutional scope

1. Obtain the approved mapping from existing `ADMIN` and account assignments to
   school-branch or madrasa context, and decide null-scope behavior.
2. Define the shared server-side resolver and permission checks; do not rely on
   route `requireRole` or UI visibility alone.
3. Apply scope to student/guardian, class/enrollment, finance/payment,
   overview/report/export and existing admin-management paths.
4. Add accountant assignment lifecycle only after its authorized actor,
   assignment representation, audit requirements and self-change protections
   are approved.
5. Test all roles against same-org foreign branch, foreign institution,
   unassigned accountant, shared guardian and org-wide authorized admin cases.

No migration is inherently required for service-only scope enforcement. A new
institution-type or assignment representation may require a separately
approved schema/migration design.

### Phase B — Payment idempotency and recovery

1. Persist client idempotency key and canonical payload fingerprint.
2. Lock/re-read invoice in a short transaction and reserve available balance.
3. Persist payment attempt and dispatch work before external provider calls.
4. Use stable per-attempt provider request identity; keep provider calls outside
   DB locks/transactions.
5. Correlate early/duplicate webhooks and reconcile uncertain attempts.
6. Enforce assigned accountant/admin scope before initiation, receipt or
   reconciliation.

Likely schema additions require an additive, rehearsed migration. Exact
provider-safe retry behavior is unresolved until documented/sandbox-verified.

### Phase C — Student/class integrity

1. Validate effective branch/class pairs in student create/update, enrollment
   and any approved transfer path.
2. Review existing mismatches without automatic branch/class correction.
3. Rehearse a composite constraint only if Prisma/MariaDB behavior and class
   deletion semantics are verified on disposable data.

Service validation can precede a schema change. Historical enrollment behavior
must remain intact.

### Phase D — Regression and release verification

Use an explicitly isolated disposable database only. Cover positive and negative
role/scope cases, CSV/PDF data, payment replay/concurrency/timeout/webhook
scenarios with a mock provider, and student/class consistency. Rehearse
migrations, backups and rollback. Production migration/deployment requires
separate explicit approval.

## 7. Minimum Regression Matrix

| Property | Required case | Expected result |
| --- | --- | --- |
| Admin context | School-branch admin tries another branch/institution; madrasa or college admin tries another institution | Denied with no data/write leakage |
| Admin role identity | Same `ADMIN` role, distinct approved context | Permissions follow assignment/context, not role string alone |
| Accountant assignment | Null/unassigned accountant accesses finance; accountant changes own scope | Denied; no mutation |
| Accountant isolation | Assigned accountant lists/details/creates invoices, payments, expenses, reports and exports | Own assignment only; foreign scope denied |
| Assignment audit | Authorized admin assigns/reassigns/removes accountant inside scope | Audit contains actor, target, before/after scope and outcome |
| Separation of duties | Platform roles attempt cross-domain actions | Only explicitly granted actions succeed |
| Shared guardian | Branch admin reads/changes guardian linked across branches | No foreign relationship leakage; cross-branch-affecting change requires approved authority |
| Payment idempotency | Same key replay, changed-payload replay, concurrent requests, provider timeout, early/duplicate webhook | One logical attempt, stable recovery, correct invoice total; no unsafe blind retry |
| Student/class consistency | Create/update/enroll/transfer with mismatched branches | Rejected atomically; no mismatch persists |

These cases must not run against the shared development database.

## 8. Unresolved Product/Architecture Decisions

1. Authoritative source and approval process for classifying existing
   Organizations as SCHOOL, MADRASA or COLLEGE. These types are confirmed, but
   the inspected `Organization` model does not store one.
2. Which institution types require Branch/campus/unit structures, including
   how branch-required Student/Class records work for an institution with no
   applicable branch.
3. How existing null-branch ADMIN accounts are authoritatively reviewed and
   assigned, including their interim access while unresolved. Null alone must
   not imply institution-wide authority; the explicit scopes are confirmed in
   Phase 10.
4. Whether madrasa- or college-wide accountant scope is valid, whether
   accountants may serve multiple units, and how those assignments are stored.
5. Whether unassigned accountants may authenticate for non-finance functions,
   or must remain inactive until assignment.
6. Shared/null-branch fee-structure visibility for branch accountants.
7. Exact create/reassign/remove accountant workflow, approval, notification,
   session revocation and audit retention policy.
8. Whether SUPER_ADMIN should retain its current IT_SECURITY account
   disable/restore permissions; final first-admin invitation delivery
   authority. IT_SECURITY's technical provisioning/security-review role is
   confirmed, not open.
9. Snippe idempotency retention, replay, status lookup and webhook correlation
   guarantees.
10. Existing Student/Class mismatch cleanup and the compatibility of the
   proposed composite constraint with the deployed Prisma/MariaDB versions.

## 9. Verification Boundaries

The original Phase 02/03 work was source analysis and design; no shared
development DB tests or provider calls were performed. Phase 05, Phase 08 and
Phase 14 updates are documentation only. They do not implement or approve any
code,
schema, migration, account assignment or production change. The repository had
pre-existing uncommitted changes at the time this documentation was prepared;
those changes were not used as authorization to implement the blueprint.
