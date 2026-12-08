# Retrofit Engineering PostgreSQL local validation

This harness is disposable and local-only. It creates a minimal `auth.users`
stub and compatibility roles; it is not a Supabase environment and must never
be pointed at Production or a shared database.

## Requirements

- PostgreSQL 15+ server and client (`initdb`, `pg_ctl`, `createdb`, `psql`).
- Run as a local PostgreSQL superuser in a disposable cluster.
- No network connection or Supabase credentials are required.

## Suggested isolated run

From the repository root:

```sh
initdb -D /tmp/micra-pgdata
pg_ctl -D /tmp/micra-pgdata -o "-p 55432 -h 127.0.0.1" -l /tmp/micra-pg.log start
createdb -p 55432 -h 127.0.0.1 micra_engineering_test
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_test -f tests/engineering/postgres/bootstrap.sql
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_test -f docs/engineering/retrofit-engineering-machine-v1.schema.sql
# Idempotency: apply the exact candidate a second time.
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_test -f docs/engineering/retrofit-engineering-machine-v1.schema.sql
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_test -f tests/engineering/postgres/acceptance.sql
pg_ctl -D /tmp/micra-pgdata stop
```

## Rollback check

Use a second disposable database. Bootstrap it, then run the schema inside an
explicit transaction and roll it back:

```sh
createdb -p 55432 -h 127.0.0.1 micra_engineering_rollback
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_rollback -f tests/engineering/postgres/bootstrap.sql
psql -v ON_ERROR_STOP=1 -p 55432 -h 127.0.0.1 -d micra_engineering_rollback -c 'BEGIN' -f docs/engineering/retrofit-engineering-machine-v1.schema.sql -c 'ROLLBACK'
psql -p 55432 -h 127.0.0.1 -d micra_engineering_rollback -Atc "select to_regnamespace('micra_engineering') is null"
```

The final query must return `t`. The bootstrap `auth` schema is intentionally
outside the schema transaction.

## Covered negative cases

- Cost estimate linked to a design revision from another project.
- Deliverable linked to a design revision from another project.
- Direct insertion of an already-approved revision.
- Negative QTO quantity.
- UPDATE and DELETE against an approved design revision.
- UPDATE and DELETE against QTO rows on an approved design revision.
- UPDATE and DELETE against immutable deliverable records.
- UPDATE and DELETE against append-only activity events.
- Backend grants present only where intended; authenticated has no direct
  table access; event history has no backend UPDATE grant.

## Limits

The harness does not validate canonical farm/cluster/zone/organisation FKs,
Director role assignment, RLS, Supabase Storage, or live application routing.
Those require an approved non-production MICRA domain schema and IAM integration.
