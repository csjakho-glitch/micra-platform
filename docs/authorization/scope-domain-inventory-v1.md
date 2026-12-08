# MICRA Scope Domain Inventory v1.0

**Repository:** `csjakho-glitch/micra-platform`  
**Branch audited:** `feat/iam-rbac-v1`  
**Audit mode:** Read-only repository inspection  
**Status:** INCOMPLETE — canonical domain schema evidence is not present in this branch  
**Security consequence:** Do not add scope foreign keys, enable scope-based RLS, or activate assignment writes from this inventory alone.

## 1. Executive finding

The repository bootstrap explicitly states that domain implementation is not included. The available repository contains a small number of CSE references and one survey/evidence reconciliation migration, but it does not contain canonical DDL for the organisation, cluster, zone, project, investment, or asset domains.

The repository documents the live Supabase domain as containing `profiles`, `farms`, `farm_members`, `survey_records`, `evidence_records`, `verification_records`, `baseline_records`, and `gef_evidence_records`. These are documented as existing canonical live tables, but their current DDL, constraints, and FK definitions are not included in this repository snapshot. The live Supabase project is documented as unavailable/inactive at the time of the prior reconciliation. This audit did not connect to or modify Supabase.

## 2. Evidence sources inspected

- `README.md`: says domain implementation is intentionally not included in the bootstrap commit.
- `lib/micra/types.ts`: defines application-level `Farm` and `SurveyRecord` shapes, not database constraints.
- `app/farms/page.tsx`: reads `public.farms` using `select('*')`.
- `apps/cse-field-survey/index.html`: submits `farm_id` and `cluster_id` to `survey_records`; form inputs are text fields and do not establish referential integrity.
- `docs/micra/MICRA_REPOSITORY_RECONCILIATION_D_PATCH_v1.0.md`: documents live canonical tables including `farms` and `farm_members`, but does not define their columns or FKs.
- `docs/micra/MICRA_REPOSITORY_RECONCILIATION_R0_WP01_CSE_SUPABASE_v1.0.md`: documents `survey_records` fields including `farm_id` and `cluster_id`.
- `apps/cse-field-survey/schema.sql`: explicitly marked LEGACY / NON-CANONICAL; must not be used to infer or recreate live schema.
- `supabase/migrations/20261013035858_micra_sync_survey_evidence_type_reconciliation.sql`: updates only the survey-to-evidence synchronization function; it does not define farm/cluster/zone/project/investment/asset tables.
- `docs/micra/MICRA_DOMAIN_CONTRACTS_v1.0.md`: lists domain areas and minimum evidence provenance, but does not define the seven scope entity schemas or their parent FKs.

## 3. Scope-by-scope inventory

| Scope | Repository evidence | Verified relationship | Status / conclusion |
|---|---|---|---|
| Organisation | No organisation table, organisation ID column, or organisation membership relation found in inspected repository files | None | NOT FOUND. Organisation scope cannot yet resolve to a canonical row. |
| Cluster | `cluster_id` appears in `Farm` and `SurveyRecord` TypeScript types; CSE form submits a `cluster_id`; no canonical cluster DDL or cluster table definition found | A conceptual Farm/SurveyRecord → Cluster reference is suggested by fields, but no FK or parent ownership chain is proven | PARTIAL / UNVERIFIED. Do not add FK to an assumed `clusters` table. |
| Zone | Role matrix and role-scope seed mention zone; no zone entity/table, zone ID column, or cluster→zone relationship found | None | NOT FOUND. No evidence for Cluster → Zone parent relation. |
| Farm | Application queries `farms`; `Farm` type includes `id`, `farm_code`, `name`, `cluster_id`, area, status and `created_by`; reconciliation docs identify `farms` and `farm_members` as canonical live tables | Farm existence is supported by application and reconciliation docs. Farm → Cluster is only suggested by nullable `cluster_id`; Farm → Farm Member relation is named but its FK/columns are not documented | PARTIAL. Farm is a known domain table, but live DDL, cluster FK, ownership/membership cardinality and organisation boundary remain unverified. |
| Project | No project table, project ID column, or investment→project relation found | None | NOT FOUND. Investor project access cannot be enforced through a project scope yet. |
| Investment | No investment table, investment ID column, investor foreign key, or investment→project relation found | None | NOT FOUND. An investment scope cannot yet be resolved to an authoritative investor-linked record. |
| Asset | No asset table, asset ID column, or asset parent relation found | None | NOT FOUND. Maintenance Officer asset scope cannot yet be resolved. |

## 4. What can and cannot be inferred

### Supported as repository/application facts

1. The application expects a `farms` relation.
2. The `Farm` TypeScript shape has a nullable `cluster_id`.
3. The `SurveyRecord` shape has `farm_id` and nullable `cluster_id`.
4. CSE submits those identifiers to `survey_records`.
5. Reconciliation documents name `farm_members` as a canonical live table.
6. Reconciliation documents name the survey/evidence lifecycle tables as canonical.

### Not established

1. That `farms.cluster_id` is a database FK to `clusters.id`.
2. That `survey_records.farm_id` and `survey_records.cluster_id` are FK-constrained or mutually consistent.
3. Whether `farm_members` records ownership, operator membership, access delegation, or all of these; no columns/cardinality are defined here.
4. Whether farms belong to an organisation directly or inherit organisation through cluster.
5. Any organisation→cluster→zone→farm hierarchy.
6. Any project→cluster/zone/farm hierarchy.
7. Any investment→investor→project relationship.
8. Any asset→zone/cluster/organisation relationship.
9. Whether one farm can belong to more than one cluster over time, and whether memberships are time-bounded.

Do not convert application TypeScript fields, text inputs, role names, or prose references into presumed database foreign keys.

## 5. Scope validation decision

The current `role_scope_types` mapping is only a role-to-scope-kind allowlist. It is not proof that a scope ID exists, is owned by an organisation, or is within a user's authority. Keep the allowlist provisional.

Before scope assignments or RLS enforcement are built, the canonical domain model must provide:

- A stable primary key for each scope entity.
- Explicit FK paths between parent and child entities.
- An authoritative organisation boundary for each entity (direct or through a documented parent chain).
- Farm ownership/legal membership semantics, including active dates, status, and revocation.
- Investor-to-investment and investment-to-project linkage.
- Asset parent linkage to zone/cluster/organisation.
- Constraints preventing cross-organisation references and orphaned children.
- Effective dating where cluster, zone, farm, owner, investor or asset membership can change.

## 6. Required read-only evidence before schema design

Obtain the current canonical schema from an approved non-production source, or an exported schema snapshot supplied by the project owner. The evidence must include:

1. `CREATE TABLE` definitions for all domain tables.
2. Primary keys, unique constraints, foreign keys and indexes.
3. Relevant enum/check constraints and soft-delete/status columns.
4. RLS policies and grants for context only (not to copy blindly).
5. A redacted relationship sample showing organisation/cluster/zone/farm membership and investor/project/asset linkage.

Do not query or alter the production Supabase project as part of this repository-only audit. The existing project status and previous access restrictions remain in force.

## 7. Provisional relationship model — not approved for implementation

The following is a candidate conceptual model only, not a claim about existing tables:

```text
Organisation
  └── Cluster
        └── Zone
              ├── Farm
              └── Asset

Farm ── Farm Member / legal owner or operator

Organisation / Cluster / Zone / Farm
  └── Project
        └── Investment ── Investor

Project / Zone / Cluster
  └── Asset
```

This model must be reconciled with the frozen MICRA architecture and actual domain contracts before implementation. Do not add all these tables merely to make the RBAC schema compile.

## 8. RBAC consequences

- Organisation scope: BLOCKED pending canonical organisation entity and authority relation.
- Cluster scope: BLOCKED pending canonical cluster entity and organisation parent relation.
- Zone scope: BLOCKED pending canonical zone entity and cluster parent relation.
- Farm scope: PARTIAL; `farms` is referenced, but ownership/membership and organisation chain are unverified.
- Project scope: BLOCKED pending project entity and parent relations.
- Investment scope: BLOCKED pending investment and investor linkage.
- Asset scope: BLOCKED pending asset entity and parent relations.

No scope should be accepted at runtime solely because a UUID exists. The future trusted resolver must resolve the entity by scope type, verify the complete parent chain and organisation boundary, verify the subject's valid membership/ownership where relevant, and fail closed on missing or ambiguous relations.

## 9. Next implementation gate

1. Obtain an approved non-production schema snapshot or authoritative migration set.
2. Reconcile the snapshot against the frozen MICRA domain contracts.
3. Produce a verified relationship/FK matrix with exact table and column names.
4. Update the role-to-scope allowlist only after each role's scope path is verified.
5. Then design scope resolver functions and RLS tests.

**Current result:** repository inventory completed; domain relationship validation is BLOCKED by missing canonical DDL. No database or RLS changes are authorised or performed.
