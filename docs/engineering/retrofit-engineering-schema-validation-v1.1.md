# Retrofit Engineering candidate schema v1.1 — validation report

**Branch:** `feat/iam-rbac-v1`  
**Validation mode:** Repository review and local harness preparation  
**Result:** HARDENED CANDIDATE — NOT EXECUTION-VERIFIED

## Changes applied

1. Corrected PL/pgSQL dollar-quoting and rewrote the revision trigger to handle INSERT, UPDATE and DELETE explicitly.
2. Added revision lifecycle transitions: draft → submitted → reviewed → approved, with rejection/supersession paths; approved revisions cannot be updated or deleted.
3. Enforced separation of duties: preparer cannot review or approve; approver must differ from reviewer.
4. Required an approved design revision before a cost estimate can be approved.
5. Added composite project/revision foreign keys so cost estimates and deliverables cannot reference a design or estimate from another project.
6. Added deliverable gates: drawing/model/QTO require approved design; RAB requires approved cost estimate.
7. Made QTO rows on approved design revisions immutable and prevented moving QTO rows into an approved revision.
8. Made deliverable records immutable and withheld UPDATE/DELETE privileges on deliverables.
9. Added append-only enforcement for activity events and withheld UPDATE/DELETE privileges on that table.
10. Added dedicated NOLOGIN owner/service roles, schema/table/function ownership transfer, and least-privilege backend grants. PUBLIC, anon and authenticated receive no direct schema/table access.
11. Added repeatable object creation patterns (IF NOT EXISTS, CREATE OR REPLACE, and drop/recreate triggers) for clean repeated application.
12. Added a disposable PostgreSQL bootstrap with a minimal auth.users stub, acceptance tests, and rollback/idempotency runbook.

## Static review findings

- The schema has no guessed foreign keys to MICRA farm/cluster/zone/organisation entities.
- Domain IDs remain provisional; domain_link_status defaults to pending_validation.
- The schema does not independently establish that an approver is a MICRA Director. That authority must be verified by the trusted server IAM assignment service before the service role performs an approval write.
- The SQL candidate does not enable RLS and grants no access to anon or authenticated.

## Execution status

**Not run.** The current execution container has none of postgres, initdb, pg_ctl, psql, Docker, or Podman installed, and no PostgreSQL parser/client library is available. Therefore no claim is made that the candidate has passed PostgreSQL syntax, idempotency, rollback, trigger, FK, or privilege tests.

The harness is ready at:
- `tests/engineering/postgres/bootstrap.sql`
- `tests/engineering/postgres/acceptance.sql`
- `tests/engineering/postgres/README.md`

## Required next gates

1. Run the documented harness in a disposable local PostgreSQL 15+ cluster and retain the actual command output.
2. Fix any PostgreSQL runtime failures and repeat until clean first-run, second-run, rollback, and negative tests pass.
3. Only after local execution passes, obtain an explicitly approved non-production MICRA schema export or migration set.
4. Reconcile exact farm/cluster/zone/organisation keys and FK paths; do not query Production.
5. Keep runtime scope activation, RLS, and UI persistence blocked until domain and IAM gates pass.

No Supabase project, Production database, RLS policy, deployment, or merge was accessed or changed in this work.
