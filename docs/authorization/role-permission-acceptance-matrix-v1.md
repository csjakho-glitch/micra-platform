# MICRA User Role Registry v1.0 — Permission & Acceptance Matrix

**Workstream:** I-02A IAM/RBAC  
**Status:** Revised assignment/scope/audit design — review required before runtime activation  
**Base branch:** `main`  
**Branch:** `feat/iam-rbac-v1`  
**Security boundary:** This document does not authorise a production migration, Supabase mutation, deployment, or release.

## 1. Source and authority

This implementation derives from:
- MICRA Master Implementation Control Register & Development Roadmap v1.0 — I-02A IAM/RBAC is a distinct R0 foundation work item.
- MICRA I-02 — R0 Foundation Module Implementation v1.0 — authentication, authorization, tenant context, and middleware are platform foundations; role/permission enforcement must precede protected persistence.
- MICRA Architecture Completion Master Register v0.1 — ACMR-018 requires a role/permission matrix, trusted claims, segregation of duties, RLS policies, and negative tests.
- MICRA P0 Remediation Design & Migration Reconciliation Package v0.1 — role/active changes must be server-authorised and audited; user-editable metadata is not an authorization source.
- MICRA Chapter 10-A and 10-E — authority is scope- and time-bound; delegation cannot exceed delegator scope; material decisions require valid authority, evidence, and conflict-of-interest controls.

The Notion documents define the implementation work order and governance constraints. They do **not** contain a complete MICRA Application role-permission worksheet. This matrix consolidates the previously accepted MICRA role decisions for implementation.

## 2. Role domains

| Domain | Role key | Display name | Assignable through MICRA Application |
|---|---|---|---|
| Platform governance | `superadmin` | Superadmin | No |
| MICRA Application | `app_admin` | Admin Aplikasi | Yes |
| MICRA Application | `micra_director` | MICRA Director | Yes |
| MICRA Application | `micra_finance` | MICRA Finance | Yes |
| MICRA Application | `cluster_manager` | Cluster Manager | Yes |
| MICRA Application | `cluster_ops_officer` | Cluster Operational Officer | Yes |
| MICRA Application | `cluster_finance` | Cluster Finance | Yes |
| MICRA Application | `zone_head` | Zone Head | Yes |
| MICRA Application | `zone_operator` | Zone Operator | Yes |
| MICRA Application | `maintenance_officer` | Maintenance Officer | Yes |
| MICRA Application | `retrofit_engineer` | Retrofit Engineer | Yes |
| MICRA Application | `investor` | Investor | Yes |
| MICRA Application | `pond_owner` | Pond Owner | Yes |
| MICRA Official Website | `web_content_admin` | Admin Web Pembelajaran dan Informasi | No |

Rules:
- Exactly one active MICRA Application role per account.
- `superadmin` and `web_content_admin` are separate security domains and cannot be assigned as MICRA Application roles.
- Legacy mapping: `admin → app_admin`, `surveyor → retrofit_engineer`, `verifier → micra_director`. Mapping is for controlled reconciliation only; do not string-replace live authorization checks.
- Role membership alone never creates authority outside its assigned organisational, cluster, zone, farm, project, investment, or asset scope.

## 3. Role-to-permission matrix

Permission keys are canonical and machine-readable. All access is additionally constrained by the subject's active scope assignment and account status.

| Role | Allowed permission keys | Explicit exclusions / boundary |
|---|---|---|
| `app_admin` | `application.support` | Technical/system support only; no implied baseline, zone-readiness, budget, finance, or business approval |
| `micra_director` | `farm.read`, `baseline.read`, `baseline.review`, `baseline.approve`, `retrofit.read`, `cluster.read`, `zone.read`, `zone.readiness.review`, `zone.readiness.approve`, `finance.read`, `finance.budget.approve`, `finance.report.approve` | Formal baseline and zone readiness approval; management-level financial approvals only as explicitly mapped |
| `micra_finance` | `farm.read`, `baseline.read`, `retrofit.read`, `cluster.read`, `zone.read`, `finance.read`, `finance.transaction.review`, `finance.budget.review` | Organisation-level financial control/review; no automatic transaction creation or budget approval |
| `cluster_manager` | `farm.read`, `baseline.read`, `baseline.review`, `retrofit.read`, `cluster.read`, `cluster.manage`, `cluster.operations.manage`, `zone.read`, `zone.readiness.review`, `finance.read`, `finance.budget.review` | Coordination and review within assigned cluster; no formal baseline or zone-readiness approval |
| `cluster_ops_officer` | `farm.read`, `baseline.read`, `retrofit.read`, `retrofit.create`, `retrofit.update`, `cluster.read`, `cluster.operations.manage`, `zone.read` | Operational execution; cannot approve own work |
| `cluster_finance` | `farm.read`, `baseline.read`, `retrofit.read`, `cluster.read`, `finance.read`, `finance.transaction.create`, `finance.transaction.update` | Records cluster transactions; no financial review or approval |
| `zone_head` | `farm.read`, `baseline.read`, `retrofit.read`, `cluster.read`, `zone.read`, `zone.manage`, `zone.operations.manage`, `zone.readiness.review`, `finance.read` | Zone supervision and review; final zone-readiness approval remains with MICRA Director |
| `zone_operator` | `farm.read`, `retrofit.read`, `retrofit.create`, `retrofit.update`, `zone.read`, `zone.operations.manage` | Operational execution only; no approval of own work |
| `maintenance_officer` | `farm.read`, `retrofit.read`, `zone.read`, `zone.maintenance.manage`, `finance.read` | Assigned asset/facility maintenance only |
| `retrofit_engineer` | `farm.read`, `baseline.read`, `baseline.create`, `baseline.update`, `retrofit.read`, `retrofit.create`, `retrofit.update`, `zone.read`, `finance.read` | Temporary/special assignment; prepares technical work and evidence but cannot approve own baseline or readiness |
| `investor` | `investment.project.read`, `investment.report.read` | Read-only access only to projects/reports linked to that investor's investment; no general MICRA finance access |
| `pond_owner` | `farm.own.read`, `farm.own.create`, `baseline.read`, `retrofit.read` | Only owned or legally assigned farms; cannot modify authoritative baseline/engineering records |

## 4. Scope matrix

| Scope type | Enforcement meaning | Minimum validation |
|---|---|---|
| Organisation | Organisation-level MICRA access | Active organisation membership/authority |
| Cluster | Access limited to assigned cluster | Cluster exists and belongs to authorised organisation |
| Zone | Access limited to assigned zone | Zone exists and belongs to assigned cluster |
| Farm | Access limited to owned, managed, or assigned farm | Ownership/legal assignment or valid membership relation |
| Project | Access limited to assigned project | Project relationship and parent organisation/cluster |
| Investment | Access limited to investor-linked investment | Investor identity and investment relationship |
| Asset | Access limited to assigned asset | Asset exists and parent scope is valid |

Fail closed on missing, expired, ambiguous, orphaned, or cross-organisation scope. A free-text `scope_id` is not sufficient for runtime enforcement until it is validated against the authoritative domain table.

### Role-to-scope assignment baseline

| Role | Permitted direct scope type |
|---|---|
| app_admin | organisation |
| micra_director | organisation |
| micra_finance | organisation |
| cluster_manager | cluster |
| cluster_ops_officer | cluster |
| cluster_finance | cluster |
| zone_head | zone |
| zone_operator | zone |
| maintenance_officer | asset |
| retrofit_engineer | farm, zone, project |
| investor | investment |
| pond_owner | farm |

These are direct assignment scopes, not an exhaustive list of records visible through parent-child inheritance. The trusted authorization resolver must prove the parent chain and the role's allowed descendant access. In particular, an investor's project/report access must be derived from the linked investment, not granted as an unrelated project scope. Confirm this baseline against actual domain relationships before migration.



## 4A. Scope-domain verification status

The role-to-scope table above is a **provisional role-to-scope-kind allowlist only**. It is not a verified domain relationship map and must not be used to construct foreign keys or RLS predicates yet. The repository inventory is recorded in `docs/authorization/scope-domain-inventory-v1.md`.

Repository evidence confirms that the application references `farms`, and the TypeScript `Farm` shape includes nullable `cluster_id`. Reconciliation documents also name `farm_members` as a canonical live table. However, the actual live DDL and foreign-key definitions are not present in this branch. Organisation, cluster, zone, project, investment, and asset entity definitions and their parent relationships are not established in the repository. Even the Farm → Cluster and Farm → Farm Member relationships remain unverified at the database constraint level.

Therefore, all seven scope types remain blocked from runtime scope assignment validation until an approved non-production schema snapshot or authoritative migration set supplies the exact tables, keys, FKs, ownership/membership semantics, and organisation boundary. Do not query or modify production Supabase for this step.

## 5. Approval and segregation-of-duties gates

| Action | Prepare / execute | Review | Final approval | Required controls |
|---|---|---|---|---|
| Farm registration | Pond Owner / authorised application workflow | Assigned operational reviewer | Per Farm Registry workflow | Verify ownership/legal assignment; prevent duplicate/overlapping claims |
| Baseline assessment | Retrofit Engineer | Cluster Manager or designated reviewer | MICRA Director | Evidence completeness; approver must not be preparer |
| Engineering / retrofit work | Retrofit Engineer / authorised operations | Cluster Manager / Zone Head | Applicable project gate; not self-approved | Assignment scope, technical evidence, immutable approved snapshot |
| Zone readiness | Zone Operator / Retrofit Engineer supplies evidence | Zone Head / Cluster Manager | MICRA Director | Evidence-backed readiness; executor cannot approve own work |
| Cluster transaction | Cluster Finance | MICRA Finance or authorised reviewer | Approved management authority | Supporting documents, budget check, audit trail |
| Organisation budget/report | MICRA Finance prepares/reviews | Independent authorised reviewer | MICRA Director under current v1 baseline | Segregation of duties and evidence |
| Role assignment/revocation | Not yet assigned | Not yet assigned | Trusted authority to be explicitly designated | No role currently receives self-service role-management permission |

No role may approve its own material work. Role membership is not a substitute for legal delegation, jurisdiction, conflict-of-interest clearance, evidence, or time validity.

## 6. Delegation rules

1. Delegation must be explicit, recorded, time-bounded, and scoped.
2. A delegate cannot receive broader permissions, scope, jurisdiction, or validity than the delegator holds.
3. Delegation does not permit self-approval or override a segregation-of-duties rule.
4. Expired or revoked delegation fails closed at action time.
5. Every material action records actor, subject, permission, scope, policy version, evidence reference, timestamp, and reason.
6. **MICRA Director is the sole authority** to grant, change, scope, or revoke MICRA Application roles and scope assignments. `app_admin` and `superadmin` have no such authority by default. The trusted server path must verify the actor's current active `micra_director` assignment and organisation-level authority at action time.

## 7. Assignment lifecycle and history

- MICRA Director is the sole role and scope assignment authority. app_admin and superadmin cannot grant, change, delegate, or revoke MICRA Application roles.
- Every grant is a distinct immutable assignment period. Role changes use revoke-old + grant-new; the role, subject, assigning actor, reason, and grant period of an existing record cannot be rewritten.
- A grant records a non-null Director actor, reason, effective_from, and optional effective_until. Revocation is one-way and records revoked_by, revoked_at, and revoke_reason.
- Exactly one MICRA Application role may be effective for a user at any instant. Overlapping periods must be rejected transactionally, including concurrent requests.
- Scope grants are separate immutable records attached to one role assignment, with their own validity and revocation metadata. A scope period must fit within its parent role-assignment period.
- Scope identifiers use UUIDs, but UUID format does not prove existence or authority. Canonical domain tables and parent relationships for cluster, zone, farm, project, investment, asset, and organisation scopes have not yet been established from the repository schema. A type-specific resolver and parent-chain/tenant validation are mandatory before any scope grant is accepted.
- Assignment and scope expiry is evaluated at request time using effective_from, effective_until, and revoked_at. No scheduled job is required for expiry to take effect.
- History is append-only and self-contained: actor, actor role, subject, assignment IDs, before/after snapshots, reason, timestamp, request ID, and trusted source are recorded. Expiry is derived from the grant period; it must not be represented as a fabricated Director action.
- The trusted server command must derive the actor from the authenticated session, verify that the actor currently holds an active MICRA Director role with organisation-level authority, and ignore any actor identity/role supplied by the browser.
- Bootstrap of the first MICRA Director must be a separately controlled, explicitly approved owner/operator action; there is no self-service bootstrap or implicit superadmin bypass.
- Retrofit Engineer assignment lifecycle: baseline assessment → engineering/design/QTO/RAB → retrofit implementation → zone-readiness technical evidence → close assignment after readiness approval.

## 8. Acceptance tests

| ID | Scenario | Expected |
|---|---|---|
| RBAC-P01 | Active user has one valid MICRA role and matching scope | Allowed only within that scope |
| RBAC-P02 | Pond Owner reads own/legally assigned farm | Allowed |
| RBAC-N01 | Pond Owner reads another user's farm | Denied |
| RBAC-P03 | Investor reads project/report linked to own investment | Allowed |
| RBAC-N02 | Investor reads unrelated investment or general MICRA finance | Denied |
| RBAC-N03 | App Admin attempts baseline or finance approval | Denied |
| RBAC-P04 | MICRA Director approves eligible baseline prepared by another actor | Allowed and audited |
| RBAC-N04 | Retrofit Engineer approves own baseline/readiness evidence | Denied |
| RBAC-N05 | Cluster Finance approves its own transaction | Denied |
| RBAC-N06 | User assigns self a role or elevates own scope | Denied |
| RBAC-N07 | User accesses expired/revoked assignment | Denied |
| RBAC-N08 | Delegate requests scope/permission beyond delegator | Denied and audited |
| RBAC-N09 | Inactive account uses a still-valid Auth session | Denied for protected operations |
| RBAC-N10 | Client directly reads/writes registry or assignment tables | Denied unless a separately approved safe read policy exists |
| RBAC-N11 | Missing/orphaned/cross-tenant scope reference | Denied |
| RBAC-P05 | MICRA Director grants/revokes role through trusted server path | Allowed; actor, reason and before/after snapshot recorded |\n|
| RBAC-N12 | `app_admin` or `superadmin` attempts role grant/revoke | Denied |\n| RBAC-N13 | Role grant periods overlap for one user | Rejected transactionally |\n| RBAC-N14 | Existing assignment identity/role/period is edited or deleted | Denied; revoke + new grant required |\n| RBAC-N15 | Scope UUID does not resolve to a valid in-scope domain record | Denied before grant; fail closed |\n| RBAC-N16 | Audit actor or reason is missing / supplied only by client | Denied; no unattributed audit event |
| RBAC-N17 | Role is granted a scope type outside its approved scope mapping | Denied |
| RBAC-N18 | Scope validity exceeds parent role-assignment validity | Denied |

Tests must run as synthetic users against an isolated non-production target. A UI visibility check is not a security test. Assert actual grants, RLS outcomes, API behavior, and audit rows.

## 9. Implementation sequence

1. Complete read-only inventory of canonical organisation, cluster, zone, farm, project, investment, and asset tables plus their parent/ownership relationships.
2. Implement a trusted server-side assignment command that accepts requests only from an active MICRA Director, validates the target user and role, and records server-verified actor/reason. The first-Director bootstrap requires separate approval.
3. Implement type-specific scope existence, parent-chain, organisation and membership validation; do not rely on UUID shape alone.
4. Validate SQL syntax and constraints in an isolated PostgreSQL test database; test concurrent overlapping grants, period containment, immutable records, and one-way revocation.
5. Only after those gates pass, design the server-side authorization helper and RLS policies; do not trust UI checks or user-editable Auth metadata.
6. Add pgTAP positive/negative tests and test grants/policies for each protected table.
7. Reconcile legacy profiles.role values through a controlled mapping; do not dual-authorize indefinitely.
8. Run non-production acceptance; production rollout requires a separate explicit approval.

## 10. Current implementation boundary

- This is an application repository workstream based on `main`, independent of PR #6 and the Farm Registry feature branch.
- No Supabase SQL has been executed.
- No production database, RLS policy, grant, function, Auth setting, Vercel setting, deployment, or pull request has been changed.
- The schema SQL in this workstream is a design reference until reviewed as a versioned migration and tested against an approved non-production target.


## 12. Retrofit Engineering Machine permission slice

The engineering permission namespace is additive to the baseline matrix. It is designed to unblock engineering work without granting the Retrofit Engineer approval authority.

| Role | Engineering permissions | Boundary |
|---|---|---|
| retrofit_engineer | project read/create/update; survey read/create/update; geometry read/create/update; design read/create/update/submit; quantity read/update; cost read/prepare; deliverable read/export | Assigned project/farm/zone only; prepares and submits technical work; cannot approve |
| cluster_manager | project/survey/geometry/design/quantity/cost read; engineering review | Assigned cluster; review only, no final approval |
| zone_head | project/survey/geometry/design/quantity/cost read; engineering review | Assigned zone; review only, no final approval |
| micra_director | project/design/deliverable read; engineering review/approve | Organisation scope; final technical approval; cannot approve own prepared work |
| micra_finance | project and cost read | Financial control context only |
| cluster_finance | project and cost read | Cluster financial context; transaction permissions remain separate |
| cluster_ops_officer / zone_operator | project and deliverable read | Operational execution against approved instructions only |
| maintenance_officer | project and deliverable read | Assigned asset maintenance context only |
| app_admin / superadmin | None by default | No implied engineering or business authority |

Permission keys added to the registry:

- engineering.project.read/create/update
- engineering.survey.read/create/update
- engineering.geometry.read/create/update
- engineering.design.read/create/update/submit
- engineering.quantity.read/update
- engineering.cost.read/prepare
- engineering.deliverable.read/export
- engineering.review
- engineering.approve

Direct scope allowlist remains role-specific: Retrofit Engineer = farm/zone/project; Cluster Manager = cluster; Zone Head = zone; MICRA Director = organisation; Finance roles = organisation/cluster as applicable; operational roles retain their existing cluster/zone/asset scope. A parent/child path must be resolved by a trusted server function; this allowlist alone does not prove access.

The current pure policy helper is a fail-closed application primitive. It accepts only a server-resolved project path, active role assignment and active scope assignments. It is not yet wired to a server route, database resolver, or RLS. Runtime activation remains blocked until canonical domain links are verified and the negative acceptance suite passes.

## 13. Engineering implementation status

- TypeScript role registry: engineering permission keys and role mappings added.
- Scope mapping: role-specific direct scope types declared.
- Policy primitive: lib/micra/engineering/authorization.ts.
- Candidate domain schema: docs/engineering/retrofit-engineering-machine-v1.schema.sql.
- Engineering implementation contract and acceptance gates: docs/engineering/retrofit-engineering-machine-v1.md.

No SQL has been executed. No production Supabase query or mutation, RLS change, deployment, merge, or PR creation has occurred.