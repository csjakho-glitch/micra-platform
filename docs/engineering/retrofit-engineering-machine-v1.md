# Retrofit Engineering Machine v1.0 — Implementation Contract

**Workstream:** MICRA Application / Retrofit Engineering Machine  
**Priority:** P0 for the current engineering workstream  
**Status:** Candidate schema v1.1 hardened; PostgreSQL execution and canonical domain reconciliation remain blocked pending an available isolated local PostgreSQL runtime and approved non-production schema evidence  
**Security boundary:** This document does not authorise a Supabase migration, production query, RLS activation, deployment, or merge.

## 1. Delivery objective

Deliver one project-centred engineering workspace that carries a farm retrofit from technical assessment through survey, geometry/design, quantity take-off, resource-based AHSP/RAB, technical review, approved snapshot, and deliverable storage.

The engineering workspace is a distinct post-approval project-management workstream. Farm assessment and retrofit eligibility remain in Module A; engineering execution begins only after the required application/approval gate.

## 2. Engineering role boundary

### Retrofit Engineer

May, within an active Director-issued assignment:
- create/read/update engineering project working records;
- create and update survey sessions and survey observations;
- prepare 2D geometry and 3D model revisions;
- prepare design calculations and hydraulic design inputs;
- prepare and update quantity take-off items;
- prepare resource-based AHSP/RAB revisions;
- submit technical revisions for review;
- export/read assigned engineering deliverables.

May not:
- grant or revoke MICRA roles or scopes;
- approve their own design, RAB, baseline, or zone readiness;
- change the canonical farm/cluster/zone relationship;
- access projects outside the resolved assignment scope;
- bypass evidence, versioning, or audit history.

### Other role lanes

| Role | Engineering responsibility |
|---|---|
| MICRA Director | Organisation-level technical approval; role/scope assignment authority remains exclusive |
| Cluster Manager | Assigned-cluster engineering review and coordination |
| Zone Head | Assigned-zone engineering review and coordination |
| MICRA Finance | Read cost estimates and financial control context; no engineering preparation |
| Cluster Finance | Read project cost context; transaction capture remains separate |
| Cluster Ops Officer / Zone Operator | Read approved engineering instructions and deliverables; operational execution only |
| Maintenance Officer | Read assigned engineering deliverables for asset/facility maintenance |
| app_admin / superadmin | No implied engineering or business approval |

The TypeScript permission registry is a policy vocabulary, not a runtime security boundary. Every production action must additionally pass trusted server-side assignment, verified scope resolution, and database RLS.

## 3. Engineering workflow

1. **Project intake** — create an engineering project only after the upstream farm/retrofit gate is satisfied.
2. **Survey** — versioned field survey, benchmark, coordinate reference, stations, offsets, existing/adjusted RL, crest/toe and structure observations.
3. **Geometry and design** — versioned 2D geometry and 3D model, design basis, water/hydraulic design, technical notes.
4. **QTO** — quantities traceable to design revision, measurement method, units, and source references.
5. **AHSP/RAB** — resource-based estimate with immutable quantity/resource/price snapshot per revision.
6. **Technical review** — independent reviewer; preparer cannot approve their own work.
7. **Approval** — authorised MICRA Director approval of the designated revision; approved revision becomes immutable.
8. **Deliverables** — compressed drawings, 3D model, QTO, RAB and reports stored in Supabase Storage; metadata and integrity hash recorded in the database.
9. **Closeout** — approved evidence and as-built/closeout records retained; no silent overwrite of prior revisions.

## 4. Frozen engineering design inputs to preserve

- Cluster implementation target: 10–20 ha; engineering test range may evaluate 14–20 ha; typically 2–3 zones per cluster.
- A zone is normally two blocks; each block contains six ponds of approximately 0.5 ha.
- Each zone planning package includes a reservoir (approximately 2,000 m²; 2,500–2,800 m³), sedimentation/biofilter area (approximately 1,000 m²), and one knock-down support building.
- Pond gross footprint working reference: approximately 70 m × 71.4 m; verify against actual survey before design freeze.
- Initial crest target of +1.0 m above existing ground is preliminary only and must not be treated as final design approval.
- Survey station offsets use positive-right convention; adaptive survey interval baseline is 10 m.
- Engineering quantities use AEA volume calculations and resource-based AHSP.
- Approved RAB and design outputs are immutable revision snapshots.
- Geometry is stored in both database representation and compressed 2D/3D deliverable files in object storage.
- Coordinate system may be local/optional where no suitable geodetic control exists; preserve benchmark and transformation metadata where applicable.

These are project design baselines, not substitutes for site-specific survey, geotechnical, hydraulic, safety, or engineering verification.

## 5. Scope and domain-link gate

The project UUID is the intended project scope identifier. farm_id, cluster_id, zone_id, and organisation_id are domain references, not verified FKs yet. Until the canonical domain relationships are confirmed in an approved non-production database:
- project domain links remain pending_validation;
- no project may be granted as a runtime scope;
- no user-facing write or read route may treat a UUID as proof of authority;
- no RLS policy may infer organisation boundaries from unverified IDs.

## 6. Acceptance gates

| ID | Acceptance test | Expected result |
|---|---|---|
| RE-01 | Retrofit Engineer has an active project assignment | Can read and prepare records only for that project |
| RE-02 | Engineer has only a farm or zone assignment | Access allowed only when server-resolved project path contains the exact assigned farm/zone ID |
| RE-03 | No active role assignment | Denied |
| RE-04 | Expired or revoked role/scope | Denied at request time |
| RE-05 | Client supplies a different farm/zone/project ID | Denied; target path must come from trusted server lookup |
| RE-06 | Engineer attempts engineering approval | Denied |
| RE-07 | Preparer attempts to approve own design/RAB | Database/application gate rejects |
| RE-08 | Project domain link is pending/rejected | Project scope cannot be activated |
| RE-09 | New design/RAB revision is created | Prior revision remains unchanged |
| RE-10 | Deliverable is exported | Storage object and DB metadata/hash remain linked to project/revision |
| RE-11 | Cross-organisation parent chain | Denied |
| RE-12 | Director grants/revokes a role | Trusted server command verifies current Director authority and appends audit history |

## 7. Implementation status

- [x] Engineering permission keys added to the application role registry.
- [x] Role-specific direct scope allowlist declared.
- [x] Pure scoped authorization policy primitive added; it fails closed and requires a server-resolved path.
- [x] Candidate SQL schema drafted for project, survey, design, QTO, AHSP/RAB, deliverables and activity history.
- [ ] Canonical domain FK reconciliation in an explicitly approved non-production database.
- [x] Candidate schema v1.1 hardening: PL/pgSQL trigger syntax, revision lifecycle, composite project/design/cost FKs, deliverable approval gates, append-only activity history, ownership and least-privilege grants.
- [x] Disposable local PostgreSQL bootstrap and acceptance harness authored.
- [ ] Execute the schema twice against a clean local PostgreSQL database; run rollback and negative acceptance tests. The current execution container has no PostgreSQL server/client binaries.
- [ ] Verify Director authority through the trusted IAM assignment service; database checks enforce separation of duties and workflow state, not role assignment.
- [ ] Trusted server-side project scope resolver and Director-only assignment command.
- [ ] RLS policies, grants and negative tests.
- [ ] Engineering UI and persistence integration.
- [ ] Typecheck/build and PostgreSQL execution validation.
- [ ] Approved non-production end-to-end acceptance.

## 8. Non-negotiable execution boundary

Do not run this SQL against Production. Do not change Production Supabase, merge the branch, create a deployment, or enable RLS until separately approved. Keep this work on feat/iam-rbac-v1 until a reviewed PR is explicitly requested.
