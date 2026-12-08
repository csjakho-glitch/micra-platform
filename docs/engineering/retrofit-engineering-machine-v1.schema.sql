-- MICRA Retrofit Engineering Machine v1.1
-- LOCAL / NON-PRODUCTION VALIDATION CANDIDATE ONLY.
-- Not a production migration. Do not apply to Production.
--
-- Preconditions:
--   * PostgreSQL 15+ (or compatible) with auth.users supplied by the
--     isolated local bootstrap harness.
--   * Execute as a database administrator for role/schema ownership setup.
--   * The canonical MICRA farm/cluster/zone/organisation domain is NOT
--     represented by guessed foreign keys here. Domain IDs remain pending.
--
-- Security boundary:
--   * No privileges for PUBLIC, anon, or authenticated.
--   * Only the trusted backend service role receives DML privileges.
--   * Director authority and trusted scope resolution remain server-side
--     IAM responsibilities; this schema does not infer them from UUIDs.

do $roles$
begin
  if not exists (select 1 from pg_roles where rolname = 'micra_engineering_owner') then
    create role micra_engineering_owner nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'micra_engineering_service') then
    create role micra_engineering_service nologin noinherit;
  end if;
end
$roles$;

create schema if not exists micra_engineering;
alter schema micra_engineering owner to micra_engineering_owner;
revoke all on schema micra_engineering from public;

create table if not exists micra_engineering.engineering_projects (
  id uuid primary key default gen_random_uuid(),
  project_code text not null unique check (length(btrim(project_code)) > 0),
  project_name text not null check (length(btrim(project_name)) > 0),
  project_type text not null default 'farm_retrofit'
    check (project_type in ('farm_retrofit', 'cluster_infrastructure', 'zone_infrastructure')),
  farm_id uuid not null,
  cluster_id uuid,
  zone_id uuid,
  organisation_id uuid,
  domain_link_status text not null default 'pending_validation'
    check (domain_link_status in ('pending_validation', 'verified', 'rejected')),
  domain_link_verified_by uuid references auth.users(id) on delete restrict,
  domain_link_verified_at timestamptz,
  domain_link_note text,
  status text not null default 'draft'
    check (status in ('draft', 'assessment', 'survey', 'design', 'costing', 'submitted', 'approved', 'in_progress', 'completed', 'on_hold', 'cancelled')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (domain_link_status = 'verified' and domain_link_verified_by is not null and domain_link_verified_at is not null)
    or (domain_link_status <> 'verified' and domain_link_verified_by is null and domain_link_verified_at is null)
  )
);

create index if not exists engineering_projects_farm_idx on micra_engineering.engineering_projects(farm_id);
create index if not exists engineering_projects_cluster_idx on micra_engineering.engineering_projects(cluster_id);
create index if not exists engineering_projects_zone_idx on micra_engineering.engineering_projects(zone_id);
create index if not exists engineering_projects_status_idx on micra_engineering.engineering_projects(status);

comment on table micra_engineering.engineering_projects is
  'Engineering project root; project UUID is the project scope identifier. Domain links remain provisional until verified against canonical domain DDL.';

create table if not exists micra_engineering.survey_sessions (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  version_no integer not null check (version_no > 0),
  survey_status text not null default 'draft'
    check (survey_status in ('draft', 'field_complete', 'checked', 'accepted', 'superseded')),
  surveyed_by uuid not null references auth.users(id) on delete restrict,
  surveyed_at timestamptz,
  coordinate_system text not null default 'local_optional'
    check (coordinate_system in ('local_optional', 'wgs84', 'utm')),
  benchmark_name text,
  benchmark_rl_m numeric(12,4),
  raw_data jsonb not null default '{}'::jsonb,
  notes text,
  created_at timestamptz not null default now(),
  unique (project_id, version_no),
  unique (id, project_id)
);

create table if not exists micra_engineering.survey_points (
  id uuid primary key default gen_random_uuid(),
  survey_session_id uuid not null references micra_engineering.survey_sessions(id) on delete restrict,
  point_code text not null,
  station_m numeric(12,3) not null,
  offset_m numeric(12,3) not null,
  existing_rl_m numeric(12,4),
  adjusted_rl_m numeric(12,4),
  point_role text not null default 'ground'
    check (point_role in ('ground', 'crest_left', 'crest_right', 'toe_left', 'toe_right', 'sump', 'gate', 'benchmark', 'other')),
  source_confidence text not null default 'E1'
    check (source_confidence in ('E0', 'E1', 'E2', 'E3', 'E4')),
  evidence jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (survey_session_id, point_code)
);
create index if not exists survey_points_session_station_idx
  on micra_engineering.survey_points(survey_session_id, station_m, offset_m);

create table if not exists micra_engineering.design_revisions (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  revision_no integer not null check (revision_no > 0),
  design_status text not null default 'draft'
    check (design_status in ('draft', 'submitted', 'reviewed', 'approved', 'rejected', 'superseded')),
  design_basis jsonb not null default '{}'::jsonb,
  geometry_2d jsonb not null default '{}'::jsonb,
  model_3d jsonb not null default '{}'::jsonb,
  hydraulic_design jsonb not null default '{}'::jsonb,
  technical_notes text,
  prepared_by uuid not null references auth.users(id) on delete restrict,
  submitted_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete restrict,
  reviewed_at timestamptz,
  approved_by uuid references auth.users(id) on delete restrict,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (project_id, revision_no),
  unique (id, project_id),
  check ((design_status <> 'reviewed') or (reviewed_by is not null and reviewed_at is not null)),
  check ((design_status <> 'approved') or
    (reviewed_by is not null and reviewed_at is not null and approved_by is not null and approved_at is not null)),
  check (approved_by is null or approved_by <> prepared_by)
);
create index if not exists design_revisions_project_status_idx
  on micra_engineering.design_revisions(project_id, design_status, revision_no desc);

create table if not exists micra_engineering.quantity_items (
  id uuid primary key default gen_random_uuid(),
  design_revision_id uuid not null references micra_engineering.design_revisions(id) on delete restrict,
  item_code text not null,
  description text not null,
  work_section text not null,
  unit text not null,
  quantity numeric(18,4) not null check (quantity >= 0),
  measurement_method text not null,
  source_reference jsonb not null default '{}'::jsonb,
  prepared_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (design_revision_id, item_code)
);

create table if not exists micra_engineering.cost_estimate_revisions (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  design_revision_id uuid not null,
  revision_no integer not null check (revision_no > 0),
  estimate_status text not null default 'draft'
    check (estimate_status in ('draft', 'submitted', 'reviewed', 'approved', 'rejected', 'superseded')),
  pricing_basis text not null default 'resource_based_ahsp',
  resource_snapshot jsonb not null default '{}'::jsonb,
  quantity_snapshot jsonb not null default '[]'::jsonb,
  subtotal numeric(18,2) not null default 0 check (subtotal >= 0),
  contingency numeric(18,2) not null default 0 check (contingency >= 0),
  total_amount numeric(18,2) not null default 0 check (total_amount >= 0),
  currency_code char(3) not null default 'IDR' check (currency_code ~ '^[A-Z]{3}$'),
  prepared_by uuid not null references auth.users(id) on delete restrict,
  reviewed_by uuid references auth.users(id) on delete restrict,
  reviewed_at timestamptz,
  approved_by uuid references auth.users(id) on delete restrict,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (project_id, revision_no),
  unique (id, project_id),
  foreign key (design_revision_id, project_id)
    references micra_engineering.design_revisions(id, project_id) on delete restrict,
  check ((estimate_status <> 'reviewed') or (reviewed_by is not null and reviewed_at is not null)),
  check ((estimate_status <> 'approved') or
    (reviewed_by is not null and reviewed_at is not null and approved_by is not null and approved_at is not null)),
  check (approved_by is null or approved_by <> prepared_by)
);

-- Approved revisions cannot be edited or deleted. Approval transition must
-- follow review and separation-of-duties checks. Director authorization itself
-- is verified by the trusted server IAM layer before invoking the write.
create or replace function micra_engineering.guard_revision_lifecycle()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
declare
  v_old_status text;
  v_new_status text;
  v_prepared_by text;
  v_reviewed_by text;
  v_approved_by text;
  v_design_status text;
begin
  if tg_op = 'DELETE' then
    v_old_status := coalesce(to_jsonb(old)->>'design_status', to_jsonb(old)->>'estimate_status');
    if v_old_status = 'approved' then
      raise exception 'Approved engineering revisions are immutable' using errcode = '55000';
    end if;
    return old;
  end if;

  v_new_status := coalesce(to_jsonb(new)->>'design_status', to_jsonb(new)->>'estimate_status');
  v_prepared_by := to_jsonb(new)->>'prepared_by';
  v_reviewed_by := to_jsonb(new)->>'reviewed_by';
  v_approved_by := to_jsonb(new)->>'approved_by';

  if tg_op = 'INSERT' then
    if v_new_status <> 'draft' then
      raise exception 'Engineering revisions must be created as draft' using errcode = '23514';
    end if;
    return new;
  end if;

  v_old_status := coalesce(to_jsonb(old)->>'design_status', to_jsonb(old)->>'estimate_status');
  if v_old_status = 'approved' then
    raise exception 'Approved engineering revisions are immutable' using errcode = '55000';
  end if;

  if v_old_status <> v_new_status and not (
    (v_old_status = 'draft' and v_new_status = 'submitted') or
    (v_old_status = 'submitted' and v_new_status in ('reviewed','rejected')) or
    (v_old_status = 'reviewed' and v_new_status in ('approved','rejected')) or
    (v_old_status in ('draft','submitted','reviewed','rejected') and v_new_status = 'superseded')
  ) then
    raise exception 'Invalid engineering revision status transition: % -> %', v_old_status, v_new_status
      using errcode = '23514';
  end if;

  if v_new_status in ('reviewed','approved') then
    if v_reviewed_by is null or to_jsonb(new)->>'reviewed_at' is null then
      raise exception 'Review requires reviewer identity and timestamp' using errcode = '23514';
    end if;
    if v_reviewed_by = v_prepared_by then
      raise exception 'Preparer cannot review own engineering revision' using errcode = '23514';
    end if;
  end if;

  if v_new_status = 'approved' then
    if v_approved_by is null or to_jsonb(new)->>'approved_at' is null then
      raise exception 'Approval requires approver identity and timestamp' using errcode = '23514';
    end if;
    if v_approved_by = v_prepared_by or v_approved_by = v_reviewed_by then
      raise exception 'Approver must be distinct from preparer and reviewer' using errcode = '23514';
    end if;
    if tg_table_name = 'cost_estimate_revisions' then
      select design_status into v_design_status
      from micra_engineering.design_revisions
      where id = (to_jsonb(new)->>'design_revision_id')::uuid
        and project_id = (to_jsonb(new)->>'project_id')::uuid;
      if v_design_status is distinct from 'approved' then
        raise exception 'Cost estimate can be approved only against an approved design revision'
          using errcode = '23514';
      end if;
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists design_revisions_lifecycle_guard on micra_engineering.design_revisions;
create trigger design_revisions_lifecycle_guard
before insert or update or delete on micra_engineering.design_revisions
for each row execute function micra_engineering.guard_revision_lifecycle();

drop trigger if exists cost_estimate_revisions_lifecycle_guard on micra_engineering.cost_estimate_revisions;
create trigger cost_estimate_revisions_lifecycle_guard
before insert or update or delete on micra_engineering.cost_estimate_revisions
for each row execute function micra_engineering.guard_revision_lifecycle();

create table if not exists micra_engineering.deliverables (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  design_revision_id uuid,
  cost_estimate_revision_id uuid,
  deliverable_type text not null
    check (deliverable_type in ('survey_csv', 'drawing_2d', 'model_3d', 'qto', 'rab', 'technical_report', 'photo_evidence', 'other')),
  storage_bucket text not null check (length(btrim(storage_bucket)) > 0),
  storage_path text not null check (length(btrim(storage_path)) > 0),
  content_sha256 text check (content_sha256 is null or content_sha256 ~ '^[0-9a-f]{64}$'),
  metadata jsonb not null default '{}'::jsonb,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (storage_bucket, storage_path),
  foreign key (design_revision_id, project_id)
    references micra_engineering.design_revisions(id, project_id) on delete restrict,
  foreign key (cost_estimate_revision_id, project_id)
    references micra_engineering.cost_estimate_revisions(id, project_id) on delete restrict,
  check (design_revision_id is not null or cost_estimate_revision_id is not null or deliverable_type in ('survey_csv', 'photo_evidence', 'technical_report', 'other'))
);

create or replace function micra_engineering.guard_deliverable_revision()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
declare
  v_design_status text;
  v_estimate_status text;
begin
  if new.deliverable_type in ('drawing_2d','model_3d','qto') then
    if new.design_revision_id is null then
      raise exception 'This deliverable type requires a design revision' using errcode = '23514';
    end if;
    select design_status into v_design_status
    from micra_engineering.design_revisions
    where id = new.design_revision_id and project_id = new.project_id;
    if v_design_status is distinct from 'approved' then
      raise exception 'Final design deliverables require an approved design revision' using errcode = '23514';
    end if;
  end if;
  if new.deliverable_type = 'rab' then
    if new.cost_estimate_revision_id is null then
      raise exception 'RAB deliverable requires a cost estimate revision' using errcode = '23514';
    end if;
    select estimate_status into v_estimate_status
    from micra_engineering.cost_estimate_revisions
    where id = new.cost_estimate_revision_id and project_id = new.project_id;
    if v_estimate_status is distinct from 'approved' then
      raise exception 'RAB deliverable requires an approved cost estimate revision' using errcode = '23514';
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists deliverables_revision_guard on micra_engineering.deliverables;
create trigger deliverables_revision_guard
before insert or update on micra_engineering.deliverables
for each row execute function micra_engineering.guard_deliverable_revision();

create or replace function micra_engineering.guard_quantity_item_revision()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
declare
  v_design_status text;
begin
  select design_status into v_design_status
  from micra_engineering.design_revisions
  where id = old.design_revision_id;
  if v_design_status = 'approved' then
    raise exception 'QTO items on an approved design revision are immutable; create a new revision'
      using errcode = '55000';
  end if;
  if tg_op = 'UPDATE' and new.design_revision_id is distinct from old.design_revision_id then
    select design_status into v_design_status
    from micra_engineering.design_revisions
    where id = new.design_revision_id;
    if v_design_status = 'approved' then
      raise exception 'QTO items cannot be moved into an approved design revision'
        using errcode = '55000';
    end if;
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists quantity_items_revision_guard on micra_engineering.quantity_items;
create trigger quantity_items_revision_guard
before update or delete on micra_engineering.quantity_items
for each row execute function micra_engineering.guard_quantity_item_revision();

create or replace function micra_engineering.reject_deliverable_mutation()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
begin
  raise exception 'Engineering deliverables are immutable; create a new deliverable record'
    using errcode = '55000';
end;
$function$;

drop trigger if exists deliverables_append_only on micra_engineering.deliverables;
create trigger deliverables_append_only
before update or delete on micra_engineering.deliverables
for each row execute function micra_engineering.reject_deliverable_mutation();

create table if not exists micra_engineering.activity_events (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  event_key text not null check (length(btrim(event_key)) > 0),
  entity_type text not null check (length(btrim(entity_type)) > 0),
  entity_id uuid,
  reason text,
  before_state jsonb,
  after_state jsonb not null default '{}'::jsonb,
  request_id text,
  created_at timestamptz not null default now()
);
create index if not exists engineering_activity_project_timeline_idx
  on micra_engineering.activity_events(project_id, created_at desc);

create or replace function micra_engineering.reject_activity_event_mutation()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
begin
  raise exception 'Engineering activity history is append-only' using errcode = '55000';
end;
$function$;

drop trigger if exists activity_events_append_only on micra_engineering.activity_events;
create trigger activity_events_append_only
before update or delete on micra_engineering.activity_events
for each row execute function micra_engineering.reject_activity_event_mutation();

create or replace function micra_engineering.set_updated_at()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $function$
begin
  new.updated_at := clock_timestamp();
  return new;
end;
$function$;
drop trigger if exists engineering_projects_set_updated_at on micra_engineering.engineering_projects;
create trigger engineering_projects_set_updated_at
before update on micra_engineering.engineering_projects
for each row execute function micra_engineering.set_updated_at();

-- Transfer ownership to a dedicated NOLOGIN owner. Runtime access is granted
-- separately to a trusted backend role; anon/authenticated receive nothing.
alter table micra_engineering.engineering_projects owner to micra_engineering_owner;
alter table micra_engineering.survey_sessions owner to micra_engineering_owner;
alter table micra_engineering.survey_points owner to micra_engineering_owner;
alter table micra_engineering.design_revisions owner to micra_engineering_owner;
alter table micra_engineering.quantity_items owner to micra_engineering_owner;
alter table micra_engineering.cost_estimate_revisions owner to micra_engineering_owner;
alter table micra_engineering.deliverables owner to micra_engineering_owner;
alter table micra_engineering.activity_events owner to micra_engineering_owner;
alter function micra_engineering.guard_revision_lifecycle() owner to micra_engineering_owner;
alter function micra_engineering.reject_activity_event_mutation() owner to micra_engineering_owner;
alter function micra_engineering.guard_deliverable_revision() owner to micra_engineering_owner;
alter function micra_engineering.guard_quantity_item_revision() owner to micra_engineering_owner;
alter function micra_engineering.reject_deliverable_mutation() owner to micra_engineering_owner;
alter function micra_engineering.set_updated_at() owner to micra_engineering_owner;

revoke all on all tables in schema micra_engineering from public;
revoke all on all functions in schema micra_engineering from public;
revoke all on all sequences in schema micra_engineering from public;

-- No direct end-user access. Backend membership is conditional for portable
-- local PostgreSQL and Supabase role layouts.
do $grants$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on schema micra_engineering from anon';
    execute 'revoke all on all tables in schema micra_engineering from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on schema micra_engineering from authenticated';
    execute 'revoke all on all tables in schema micra_engineering from authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant micra_engineering_service to service_role';
  end if;
end
$grants$;

grant usage on schema micra_engineering to micra_engineering_service;
grant select, insert, update on
  micra_engineering.engineering_projects,
  micra_engineering.survey_sessions,
  micra_engineering.survey_points,
  micra_engineering.design_revisions,
  micra_engineering.quantity_items,
  micra_engineering.cost_estimate_revisions
to micra_engineering_service;
grant select, insert on
  micra_engineering.deliverables,
  micra_engineering.activity_events
to micra_engineering_service;
grant execute on function micra_engineering.guard_revision_lifecycle() to micra_engineering_service;
grant execute on function micra_engineering.reject_activity_event_mutation() to micra_engineering_service;
grant execute on function micra_engineering.guard_deliverable_revision() to micra_engineering_service;
grant execute on function micra_engineering.guard_quantity_item_revision() to micra_engineering_service;
grant execute on function micra_engineering.reject_deliverable_mutation() to micra_engineering_service;
grant execute on function micra_engineering.set_updated_at() to micra_engineering_service;

comment on schema micra_engineering is
  'Candidate engineering persistence schema. Domain FKs and runtime authorization remain gated on canonical non-production schema reconciliation.';
