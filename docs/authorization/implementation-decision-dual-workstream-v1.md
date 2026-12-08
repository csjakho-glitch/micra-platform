# MICRA Application — Dual Workstream Implementation Decision v1.0

**Decision status:** APPROVED AS THE IMPLEMENTATION SEQUENCE  
**Repository:** csjakho-glitch/micra-platform  
**Working branch:** feat/iam-rbac-v1  
**Priority:** Retrofit Engineering Machine first  
**Effective scope:** Non-production implementation and validation only

## 1. Decision

MICRA Application implementation will proceed through two coordinated workstreams:

1. **Engineering Workstream** — validate the candidate engineering schema in a non-production environment; implement a trusted server-side scope resolver; then implement engineering persistence and user interface.
2. **IAM Workstream** — implement role/scope assignment and append-only assignment history under the exclusive authority of MICRA Director; then test permissions and negative cases for every role in parallel.

The two workstreams may progress concurrently where dependencies permit. Neither workstream may bypass the shared security contract: a user action is allowed only when the authenticated actor, active role assignment, active scope assignment, verified domain path, permission, and database policy all agree.

## 2. Workstream A — Engineering

### A1. Candidate schema validation
- Use the candidate SQL at `docs/engineering/retrofit-engineering-machine-v1.schema.sql`.
- Validate syntax and constraints in an approved non-production PostgreSQL/Supabase environment only.
- Reconcile references to canonical farms, clusters, zones, organisations, and authenticated users before adding foreign keys.
- Confirm storage bucket/path strategy, revision uniqueness, immutable approved snapshots, and audit-event retention.
- Record validation evidence and any schema amendments before promoting the candidate to a migration.
- Do not infer domain relationships from UUID values or client form fields.

### A2. Trusted scope resolver
- Resolve project → farm → zone → cluster → organisation from trusted server-side database records.
- Reject missing, ambiguous, inactive, cross-organisation, or inconsistent parent links.
- Treat `engineering_projects.id` as the project-scope identifier only after the project row and its domain links are validated.
- Never accept client-supplied parent IDs or scope paths as proof of authority.
- Match the resolved path to the actor's active MICRA role and scope assignments on every protected request.
- Fail closed when any relationship or assignment cannot be established.

### A3. Engineering persistence and UI
- Persist project intake, versioned survey sessions and points, design revisions, 2D/3D geometry, quantity items, cost estimate/RAB revisions, deliverable metadata, and activity events.
- Enforce upstream approval gates before project intake.
- Keep working revisions editable only by authorised preparers; approved design and cost snapshots immutable.
- Build UI only on top of the trusted resolver and protected server operations.
- Deliver survey → geometry/design → QTO → resource-based AHSP/RAB → review/approval → deliverables/closeout.

## 3. Workstream B — IAM

### B1. MICRA Director-controlled assignment and history
- Implement grant/revoke commands for MICRA Application roles and scopes.
- Only a server-verified, currently authorised `micra_director` may grant or revoke roles/scopes.
- `app_admin` and `superadmin` have no implicit role-assignment authority.
- First MICRA Director bootstrap requires a separately approved owner/operator procedure; no automatic superadmin bypass.
- Exactly one effective MICRA Application role per account at a time.
- Grant and revoke events must be auditable and append-only, with actor, target, role/scope, reason, effective dates, request correlation, and before/after state.
- Changes are represented by revoking the previous assignment and creating a new assignment period; do not rewrite historical grant periods.
- Prevent overlapping active role periods and scope periods extending beyond their parent role assignment.

### B2. Parallel permission testing
- Test every registered MICRA Application role against every permission group.
- Include positive and negative tests for wrong role, wrong scope, expired/revoked assignment, missing assignment, cross-farm/zone/cluster/organisation access, self-approval, and client-supplied actor/scope spoofing.
- Verify role-specific scope boundaries and segregation of duties.
- Test `superadmin` and `web_content_admin` as separate domains; neither inherits MICRA Application business permissions.
- Permission tests must exercise server/database enforcement, not UI visibility alone.

## 4. Dependency and integration gates

| Gate | Required evidence | Blocks |
|---|---|---|
| G1 — Non-production schema validation | Successful SQL parse/apply, catalog inspection, constraint tests, and rollback evidence | Runtime project persistence |
| G2 — Domain path verification | Verified canonical parent links and cross-organisation negative tests | Trusted scope resolver activation |
| G3 — IAM command integrity | Director actor verification, grant/revoke tests, immutable history, overlap prevention | Role/scope assignment in runtime |
| G4 — Engineering authorization | Resolver + active role/scope checks + fail-closed tests | Protected engineering API/UI |
| G5 — Persistence and UI | CRUD, revision, audit, storage, and authorization acceptance | Engineering release candidate |
| G6 — All-role permission suite | Positive and negative coverage for all roles | IAM acceptance |

Engineering schema validation and IAM command development may proceed concurrently. Runtime engineering authorization requires both a verified domain path and reliable IAM assignment data. Engineering UI integration follows protected persistence, not the other way around.

## 5. Parallel execution lanes

The work can be split into independent slices:
- Engineering data model and migration validation.
- Engineering trusted scope resolution and negative tests.
- IAM Director grant/revoke command and assignment history.
- Role-permission test matrix and automated tests.
- Engineering persistence/UI integration after G1–G4.

Shared files and schema contracts require a single integration owner; parallel work must not create competing definitions of role keys, permission keys, scope types, or project/domain identifiers.

## 6. Safety and change-control boundaries

This decision authorises implementation planning and repository changes on the working branch only. It does not authorise:
- querying or modifying Production Supabase;
- running candidate SQL against Production;
- enabling Production RLS or changing Production grants/policies;
- creating or using a paid Supabase branch;
- merging to `main`, creating a PR, or deploying;
- granting actual user roles in a live environment.

Any non-production database connection or schema application must use an explicitly approved non-production target. If none is available, continue with local PostgreSQL/static validation and keep runtime activation blocked.

## 7. Immediate next actions

1. Add a reproducible local/non-production validation harness for the candidate engineering SQL.
2. Review the candidate schema for idempotency, PostgreSQL correctness, ownership, grants, and cross-schema references.
3. Implement the trusted domain resolver interface and its fail-closed test suite, leaving the database adapter disabled until G1/G2.
4. Implement Director-only grant/revoke service and append-only history, with no bootstrap bypass.
5. Generate the role × permission × scope test matrix and execute it in parallel with engineering unit tests.
6. Connect engineering persistence and UI only after the authorization gates pass.

**Acceptance principle:** parallel development is permitted; security authority and runtime activation remain gated and centrally verified.
