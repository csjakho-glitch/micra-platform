-- MICRA Retrofit Engineering Machine v1.0
-- DESIGN CANDIDATE ONLY — NOT A SUPABASE MIGRATION.
-- Do not execute against Production. Do not activate until the existing
-- farms/profile schema is reconciled in an approved non-production database.
--
-- Important boundary:
--   * engineering_projects.id is the canonical "project" scope ID for this
--     workstream once this schema is approved and deployed.
--   * farm_id is intentionally not FK-constrained here because the canonical
--     public.farms DDL and key type have not been verified in this repository.
--   * domain_link_status must remain 'pending_validation' until a trusted
--     server resolver proves the farm/cluster/zone/organisation relationship.
--   * No RLS policies, grants, or client write paths are defined in this file.

create schema if not exists micra_engineering;

create table micra_engineering.engineering_projects (
  id uuid primary key default gen_random_uuid(),
  project_code text not null unique,
  project_name text not null,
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
    or domain_link_status <> 'verified'
  )
);

create index engineering_projects_farm_idx
  on micra_engineering.engineering_projects(farm_id);
create index engineering_projects_cluster_idx
  on micra_engineering.engineering_projects(cluster_id);
create index engineering_projects_zone_idx
  on micra_engineering.engineering_projects(zone_id);
create index engineering_projects_status_idx
  on micra_engineering.engineering_projects(status);

comment on table micra_engineering.engineering_projects is
  'Engineering project root; project UUID is the project scope identifier. Domain links are provisional until verified against canonical farm/cluster/zone tables.';

create table micra_engineering.survey_sessions (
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
  unique (project_id, version_no)
);

create table micra_engineering.survey_points (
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

create index survey_points_session_station_idx
  on micra_engineering.survey_points(survey_session_id, station_m, offset_m);

create table micra_engineering.design_revisions (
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
  check (
    (design_status <> 'approved')
    or (approved_by is not null and approved_at is not null)
  ),
  check (approved_by is null or approved_by <> prepared_by)
);

create index design_revisions_project_status_idx
  on micra_engineering.design_revisions(project_id, design_status, revision_no desc);

create table micra_engineering.quantity_items (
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

create table micra_engineering.cost_estimate_revisions (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  design_revision_id uuid not null references micra_engineering.design_revisions(id) on delete restrict,
  revision_no integer not null check (revision_no > 0),
  estimate_status text not null default 'draft'
    check (estimate_status in ('draft', 'submitted', 'reviewed', 'approved', 'rejected', 'superseded')),
  pricing_basis text not null default 'resource_based_ahsp',
  resource_snapshot jsonb not null default '{}'::jsonb,
  quantity_snapshot jsonb not null default '[]'::jsonb,
  subtotal numeric(18,2) not null default 0 check (subtotal >= 0),
  contingency numeric(18,2) not null default 0 check (contingency >= 0),
  total_amount numeric(18,2) not null default 0 check (total_amount >= 0),
  currency_code char(3) not null default 'IDR',
  prepared_by uuid not null references auth.users(id) on delete restrict,
  approved_by uuid references auth.users(id) on delete restrict,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (project_id, revision_no),
  check (
    (estimate_status <> 'approved')
    or (approved_by is not null and approved_at is not null)
  ),
  check (approved_by is null or approved_by <> prepared_by)
);

-- Approved technical/cost revisions are immutable snapshots.
create function micra_engineering.guard_approved_snapshot_immutable()
returns trigger
language plpgsql
set search_path = pg_catalog, micra_engineering
as $
declare
  v_old_status text;
begin
  v_old_status := coalesce(
    to_jsonb(old)->>'design_status',
    to_jsonb(old)->>'estimate_status'
  );

  if v_old_status = 'approved' then
    raise exception 'Approved engineering snapshots are immutable';
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$;

create trigger design_revisions_immutable_after_approval
before update or delete on micra_engineering.design_revisions
for each row execute function micra_engineering.guard_approved_snapshot_immutable();

create trigger cost_estimate_revisions_immutable_after_approval
before update or delete on micra_engineering.cost_estimate_revisions
for each row execute function micra_engineering.guard_approved_snapshot_immutable();

create table micra_engineering.deliverables (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  design_revision_id uuid references micra_engineering.design_revisions(id) on delete restrict,
  cost_estimate_revision_id uuid references micra_engineering.cost_estimate_revisions(id) on delete restrict,
  deliverable_type text not null
    check (deliverable_type in ('survey_csv', 'drawing_2d', 'model_3d', 'qto', 'rab', 'technical_report', 'photo_evidence', 'other')),
  storage_bucket text not null,
  storage_path text not null,
  content_sha256 text,
  metadata jsonb not null default '{}'::jsonb,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (storage_bucket, storage_path)
);

create table micra_engineering.activity_events (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references micra_engineering.engineering_projects(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  event_key text not null,
  entity_type text not null,
  entity_id uuid,
  reason text,
  before_state jsonb,
  after_state jsonb not null default '{}'::jsonb,
  request_id text,
  created_at timestamptz not null default now()
);

create index engineering_activity_project_timeline_idx
  on micra_engineering.activity_events(project_id, created_at desc);

-- Security activation checklist (intentionally not implemented here):
-- 1. Reconcile public.farms.id and existing cluster/zone/organisation relations.
-- 2. Add exact FK constraints only after those canonical keys are confirmed.
-- 3. Resolve project/farm/zone/cluster/organisation path on the server.
-- 4. Require an active public.user_role_assignments row and matching
--    public.user_scope_assignments row for every protected operation.
-- 5. Add RLS policies and least-privilege grants in a separately reviewed
--    migration. Do not expose these tables to anon/authenticated beforehand.
-- 6. Enforce immutable approved design and cost snapshots in database triggers.
