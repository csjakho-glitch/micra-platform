-- MICRA User Role Registry v1.1 — schema design reference only.
-- NOT a Supabase migration. Do not execute directly.
-- Assignment writes must later be exposed only through a trusted server-side
-- command that authenticates the actor as an active MICRA Director.
-- No RLS policies or client grants are defined in this design.

create table public.role_registry (
  role_key text primary key,
  display_name text not null,
  domain text not null check (domain in ('platform', 'micra_application', 'website')),
  description text not null,
  assignable_in_application boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (role_key, domain)
);

create table public.permission_registry (
  permission_key text primary key,
  resource text not null,
  action text not null,
  description text not null,
  created_at timestamptz not null default now()
);

create table public.role_permissions (
  role_key text not null,
  role_domain text not null default 'micra_application'
    check (role_domain = 'micra_application'),
  permission_key text not null references public.permission_registry(permission_key) on update restrict on delete restrict,
  created_at timestamptz not null default now(),
  primary key (role_key, permission_key),
  foreign key (role_key, role_domain)
    references public.role_registry(role_key, domain)
    on update restrict on delete restrict
);

-- One row represents one grant period. A role change is always revoke-old +
-- grant-new; role_key/user_id/effective dates are never edited in place.
create table public.user_role_assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  role_key text not null,
  role_domain text not null default 'micra_application'
    check (role_domain = 'micra_application'),
  assigned_by uuid not null references auth.users(id) on delete restrict,
  effective_from timestamptz not null,
  effective_until timestamptz,
  reason text not null check (length(btrim(reason)) > 0),
  revoked_at timestamptz,
  revoked_by uuid references auth.users(id) on delete restrict,
  revoke_reason text,
  created_at timestamptz not null default now(),
  foreign key (role_key, role_domain)
    references public.role_registry(role_key, domain)
    on update restrict on delete restrict,
  check (effective_until is null or effective_until > effective_from),
  check (
    (revoked_at is null and revoked_by is null and revoke_reason is null)
    or
    (revoked_at is not null and revoked_by is not null
      and revoke_reason is not null and length(btrim(revoke_reason)) > 0)
  ),
  check (revoked_at is null or revoked_at >= effective_from)
);

create index user_role_assignments_user_history
  on public.user_role_assignments(user_id, created_at desc);
create index user_role_assignments_user_period
  on public.user_role_assignments(user_id, effective_from, effective_until);

-- Allowed scope types are role-specific; scope inheritance is resolved by
-- the trusted authorizer, never inferred from a broad client-supplied ID.
create table public.role_scope_types (
  role_key text not null,
  role_domain text not null default 'micra_application'
    check (role_domain = 'micra_application'),
  scope_type text not null check (
    scope_type in ('organisation', 'cluster', 'zone', 'farm', 'project', 'investment', 'asset')
  ),
  primary key (role_key, scope_type),
  foreign key (role_key, role_domain)
    references public.role_registry(role_key, domain)
    on update restrict on delete restrict
);

-- A scope grant is immutable apart from its one-way revocation metadata.
-- scope_id is UUID-shaped, but its FK cannot safely be declared until the
-- canonical cluster/zone/farm/project/investment/asset tables are inventoried.
create table public.user_scope_assignments (
  id uuid primary key default gen_random_uuid(),
  role_assignment_id uuid not null
    references public.user_role_assignments(id) on delete restrict,
  scope_type text not null check (
    scope_type in ('organisation', 'cluster', 'zone', 'farm', 'project', 'investment', 'asset')
  ),
  scope_id uuid not null,
  assigned_by uuid not null references auth.users(id) on delete restrict,
  effective_from timestamptz not null,
  effective_until timestamptz,
  reason text not null check (length(btrim(reason)) > 0),
  revoked_at timestamptz,
  revoked_by uuid references auth.users(id) on delete restrict,
  revoke_reason text,
  created_at timestamptz not null default now(),
  check (effective_until is null or effective_until > effective_from),
  check (
    (revoked_at is null and revoked_by is null and revoke_reason is null)
    or
    (revoked_at is not null and revoked_by is not null
      and revoke_reason is not null and length(btrim(revoke_reason)) > 0)
  ),
  check (revoked_at is null or revoked_at >= effective_from)
);

create index user_scope_assignments_assignment_period
  on public.user_scope_assignments(role_assignment_id, scope_type, effective_from);

-- Explicit event ledger: snapshots are self-contained and actor attribution
-- is supplied by the trusted command, never inferred from auth.uid().
create table public.role_assignment_history (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (
    event_type in ('role_granted', 'role_revoked', 'scope_granted', 'scope_revoked')
  ),
  assignment_id uuid,
  scope_assignment_id uuid,
  user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  actor_role_key text not null check (actor_role_key = 'micra_director'),
  reason text not null check (length(btrim(reason)) > 0),
  before_state jsonb,
  after_state jsonb not null,
  request_id text,
  source text not null check (source in ('trusted_server')),
  created_at timestamptz not null default now(),
  check (
    (event_type in ('role_granted', 'role_revoked') and assignment_id is not null)
    or
    (event_type in ('scope_granted', 'scope_revoked') and scope_assignment_id is not null)
  )
);

create index role_assignment_history_user_timeline
  on public.role_assignment_history(user_id, created_at desc);
create index role_assignment_history_assignment_timeline
  on public.role_assignment_history(assignment_id, created_at desc);

-- Reject overlapping grant periods for the same user. The advisory lock
-- serialises concurrent grant attempts for that user before checking overlap.
create function public.prevent_overlapping_micra_roles()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  v_conflict boolean;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
  select exists (
    select 1
    from public.user_role_assignments a
    where a.user_id = new.user_id
      and a.id <> coalesce(new.id, '00000000-0000-0000-0000-000000000000'::uuid)
      and tstzrange(
        a.effective_from,
        least(
          coalesce(a.effective_until, 'infinity'::timestamptz),
          coalesce(a.revoked_at, 'infinity'::timestamptz)
        ),
        '[)'
      ) && tstzrange(
        new.effective_from,
        least(
          coalesce(new.effective_until, 'infinity'::timestamptz),
          coalesce(new.revoked_at, 'infinity'::timestamptz)
        ),
        '[)'
      )
  ) into v_conflict;
  if v_conflict then
    raise exception 'MICRA user already has an overlapping role assignment period';
  end if;
  return new;
end;
$$;

create trigger user_role_assignments_no_overlap
before insert on public.user_role_assignments
for each row execute function public.prevent_overlapping_micra_roles();

-- Assignment identity, target, role and grant period are immutable. A single
-- revoke transition is allowed; it cannot be undone or rewritten.
create function public.guard_role_assignment_update()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  if row(new.id, new.user_id, new.role_key, new.role_domain, new.assigned_by,
         new.effective_from, new.effective_until, new.reason, new.created_at)
     is distinct from
     row(old.id, old.user_id, old.role_key, old.role_domain, old.assigned_by,
         old.effective_from, old.effective_until, old.reason, old.created_at) then
    raise exception 'Role assignment grant fields are immutable';
  end if;
  if old.revoked_at is not null
     or new.revoked_at is null
     or new.revoked_by is null
     or new.revoke_reason is null
     or old.revoked_by is not null
     or old.revoke_reason is not null then
    raise exception 'Role assignment may only be revoked once';
  end if;
  return new;
end;
$$;

create trigger user_role_assignments_immutable
before update on public.user_role_assignments
for each row execute function public.guard_role_assignment_update();

create function public.guard_scope_assignment_update()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  if row(new.id, new.role_assignment_id, new.scope_type, new.scope_id,
         new.assigned_by, new.effective_from, new.effective_until,
         new.reason, new.created_at)
     is distinct from
     row(old.id, old.role_assignment_id, old.scope_type, old.scope_id,
         old.assigned_by, old.effective_from, old.effective_until,
         old.reason, old.created_at) then
    raise exception 'Scope assignment grant fields are immutable';
  end if;
  if old.revoked_at is not null
     or new.revoked_at is null
     or new.revoked_by is null
     or new.revoke_reason is null
     or old.revoked_by is not null
     or old.revoke_reason is not null then
    raise exception 'Scope assignment may only be revoked once';
  end if;
  return new;
end;
$$;

create trigger user_scope_assignments_immutable
before update on public.user_scope_assignments
for each row execute function public.guard_scope_assignment_update();

-- Reject scope kinds not authorised for the assigned role.
create function public.guard_role_scope_type()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $micra$
declare
  v_role_key text;
begin
  select role_key into strict v_role_key
  from public.user_role_assignments
  where id = new.role_assignment_id;

  if not exists (
    select 1 from public.role_scope_types
    where role_key = v_role_key and scope_type = new.scope_type
  ) then
    raise exception 'Scope type is not permitted for the assigned MICRA role';
  end if;
  return new;
end;
$micra$;

create trigger user_scope_assignments_role_scope_type
before insert on public.user_scope_assignments
for each row execute function public.guard_role_scope_type();

-- A scope grant must fit wholly inside its parent role grant period.
-- Existence and parent-chain checks against domain tables remain a separate
-- mandatory resolver gate before this schema can become a migration.
create function public.guard_scope_assignment_period()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $micra$
declare
  v_role public.user_role_assignments%rowtype;
begin
  select * into strict v_role
  from public.user_role_assignments
  where id = new.role_assignment_id;

  if new.effective_from < v_role.effective_from
     or (v_role.effective_until is not null and
         (new.effective_until is null or new.effective_until > v_role.effective_until))
     or (v_role.revoked_at is not null and
          (new.effective_from >= v_role.revoked_at or new.effective_until is null
           or new.effective_until > v_role.revoked_at)) then
    raise exception 'Scope assignment period must be contained within its parent role assignment';
  end if;
  return new;
end;
$micra$;

create trigger user_scope_assignments_parent_period
before insert on public.user_scope_assignments
for each row execute function public.guard_scope_assignment_period();
-- Audit triggers take the trusted actor and reason from the committed row.
create function public.log_role_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.role_assignment_history
      (event_type, assignment_id, user_id, actor_user_id, actor_role_key,
       reason, after_state, source)
    values
      ('role_granted', new.id, new.user_id, new.assigned_by, 'micra_director',
       new.reason,
       jsonb_build_object('role_key', new.role_key, 'effective_from', new.effective_from,
                          'effective_until', new.effective_until),
       'trusted_server');
    return new;
  end if;

  insert into public.role_assignment_history
    (event_type, assignment_id, user_id, actor_user_id, actor_role_key,
     reason, before_state, after_state, source)
  values
    ('role_revoked', new.id, new.user_id, new.revoked_by, 'micra_director',
     new.revoke_reason,
     jsonb_build_object('role_key', old.role_key, 'revoked_at', old.revoked_at),
     jsonb_build_object('role_key', new.role_key, 'revoked_at', new.revoked_at),
     'trusted_server');
  return new;
end;
$$;

create trigger user_role_assignments_history
after insert or update on public.user_role_assignments
for each row execute function public.log_role_assignment_history();

create function public.log_scope_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_user_id uuid;
begin
  select user_id into strict v_user_id
  from public.user_role_assignments
  where id = case when tg_op = 'INSERT' then new.role_assignment_id else new.role_assignment_id end;

  if tg_op = 'INSERT' then
    insert into public.role_assignment_history
      (event_type, scope_assignment_id, assignment_id, user_id, actor_user_id,
       actor_role_key, reason, after_state, source)
    values
      ('scope_granted', new.id, new.role_assignment_id, v_user_id, new.assigned_by,
       'micra_director', new.reason,
       jsonb_build_object('scope_type', new.scope_type, 'scope_id', new.scope_id,
                          'effective_from', new.effective_from,
                          'effective_until', new.effective_until),
       'trusted_server');
    return new;
  end if;

  insert into public.role_assignment_history
    (event_type, scope_assignment_id, assignment_id, user_id, actor_user_id,
     actor_role_key, reason, before_state, after_state, source)
  values
    ('scope_revoked', new.id, new.role_assignment_id, v_user_id, new.revoked_by,
     'micra_director', new.revoke_reason,
     jsonb_build_object('scope_type', old.scope_type, 'scope_id', old.scope_id,
                        'revoked_at', old.revoked_at),
     jsonb_build_object('scope_type', new.scope_type, 'scope_id', new.scope_id,
                        'revoked_at', new.revoked_at),
     'trusted_server');
  return new;
end;
$$;

create trigger user_scope_assignments_history
after insert or update on public.user_scope_assignments
for each row execute function public.log_scope_assignment_history();

create function public.prevent_role_history_mutation()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  raise exception 'role_assignment_history is append-only';
end;
$$;

create trigger role_assignment_history_append_only
before update or delete on public.role_assignment_history
for each row execute function public.prevent_role_history_mutation();

-- Deletion of assignment records is prohibited; retain them as history.
create function public.prevent_assignment_delete()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  raise exception 'Role and scope assignment records cannot be deleted';
end;
$$;

create trigger user_role_assignments_no_delete
before delete on public.user_role_assignments
for each row execute function public.prevent_assignment_delete();
create trigger user_scope_assignments_no_delete
before delete on public.user_scope_assignments
for each row execute function public.prevent_assignment_delete();

-- Seed all 14 registered positions. Only the 12 MICRA Application roles
-- are assignable through user_role_assignments.
insert into public.role_registry
  (role_key, display_name, domain, description, assignable_in_application)
values
  ('superadmin', 'Superadmin', 'platform', 'Platform ownership and infrastructure governance; separate from MICRA Application.', false),
  ('app_admin', 'Admin Aplikasi', 'micra_application', 'Technical administration and application support; no implicit business approval.', true),
  ('micra_director', 'MICRA Director', 'micra_application', 'Organisation management and formal baseline and zone readiness approval.', true),
  ('micra_finance', 'MICRA Finance', 'micra_application', 'Organisation-level financial control, review and consolidation.', true),
  ('cluster_manager', 'Cluster Manager', 'micra_application', 'Cluster coordination, operational review and validation.', true),
  ('cluster_ops_officer', 'Cluster Operational Officer', 'micra_application', 'Cluster operational execution and reporting.', true),
  ('cluster_finance', 'Cluster Finance', 'micra_application', 'Cluster transaction recording and documentation.', true),
  ('zone_head', 'Zone Head', 'micra_application', 'Zone supervision and readiness review.', true),
  ('zone_operator', 'Zone Operator', 'micra_application', 'Zone operational execution.', true),
  ('maintenance_officer', 'Maintenance Officer', 'micra_application', 'Assigned asset and facility maintenance.', true),
  ('retrofit_engineer', 'Retrofit Engineer', 'micra_application', 'Farm assessment, baseline preparation, engineering and retrofit evidence.', true),
  ('investor', 'Investor', 'micra_application', 'Read-only access to linked investment projects and reports.', true),
  ('pond_owner', 'Pond Owner', 'micra_application', 'Access to owned or legally managed farm information.', true),
  ('web_content_admin', 'Admin Web Pembelajaran dan Informasi', 'website', 'Website CMS administration; separate from MICRA Application.', false)
on conflict (role_key) do nothing;

-- PROVISIONAL ROLE-TO-SCOPE-KIND ALLOWLIST ONLY.
-- Not evidence of domain tables, FK relationships, ownership, or organisation boundaries.
-- See docs/authorization/scope-domain-inventory-v1.md; do not enforce until verified.
insert into public.role_scope_types (role_key, scope_type)
values
  ('app_admin', 'organisation'),
  ('micra_director', 'organisation'),
  ('micra_finance', 'organisation'),
  ('cluster_manager', 'cluster'),
  ('cluster_ops_officer', 'cluster'),
  ('cluster_finance', 'cluster'),
  ('zone_head', 'zone'),
  ('zone_operator', 'zone'),
  ('maintenance_officer', 'asset'),
  ('retrofit_engineer', 'farm'),
  ('retrofit_engineer', 'zone'),
  ('retrofit_engineer', 'project'),
  ('investor', 'investment'),
  ('pond_owner', 'farm')
on conflict (role_key, scope_type) do nothing;



insert into public.permission_registry (permission_key, resource, action, description)
values
  ('application.support', 'application', 'support', 'Limited technical application support.'),
  ('farm.read', 'farm', 'read', 'Read farm data within assigned scope.'),
  ('farm.create', 'farm', 'create', 'Create farm records within assigned scope.'),
  ('farm.update', 'farm', 'update', 'Update farm records within assigned scope.'),
  ('baseline.read', 'baseline', 'read', 'Read baseline and assessment records within scope.'),
  ('baseline.create', 'baseline', 'create', 'Prepare baseline records.'),
  ('baseline.update', 'baseline', 'update', 'Update draft baseline records.'),
  ('baseline.review', 'baseline', 'review', 'Review baseline completeness and consistency.'),
  ('baseline.approve', 'baseline', 'approve', 'Formally approve baseline at organisation level.'),
  ('retrofit.read', 'retrofit', 'read', 'Read retrofit and engineering records within scope.'),
  ('retrofit.create', 'retrofit', 'create', 'Create retrofit and engineering records.'),
  ('retrofit.update', 'retrofit', 'update', 'Update assigned retrofit work and evidence.'),
  ('cluster.read', 'cluster', 'read', 'Read assigned cluster information.'),
  ('cluster.manage', 'cluster', 'manage', 'Manage assigned cluster coordination.'),
  ('cluster.operations.manage', 'cluster_operations', 'manage', 'Manage assigned cluster operations.'),
  ('cluster.finance.manage', 'cluster_finance', 'manage', 'Manage assigned cluster finance records.'),
  ('zone.read', 'zone', 'read', 'Read assigned zone information.'),
  ('zone.manage', 'zone', 'manage', 'Manage assigned zone.'),
  ('zone.operations.manage', 'zone_operations', 'manage', 'Manage assigned zone operations.'),
  ('zone.maintenance.manage', 'zone_maintenance', 'manage', 'Manage assigned asset maintenance.'),
  ('zone.readiness.review', 'zone_readiness', 'review', 'Review zone readiness evidence.'),
  ('zone.readiness.approve', 'zone_readiness', 'approve', 'Formally approve zone readiness at organisation level.'),
  ('finance.read', 'finance', 'read', 'Read financial information within approved scope.'),
  ('finance.transaction.create', 'finance_transaction', 'create', 'Record a cluster transaction.'),
  ('finance.transaction.update', 'finance_transaction', 'update', 'Update a cluster transaction before finalisation.'),
  ('finance.transaction.review', 'finance_transaction', 'review', 'Review transaction documentation and controls.'),
  ('finance.budget.review', 'finance_budget', 'review', 'Review budget availability and consistency.'),
  ('finance.budget.approve', 'finance_budget', 'approve', 'Approve organisation budget allocation and changes.'),
  ('finance.report.approve', 'finance_report', 'approve', 'Approve organisation-level financial reporting.'),
  ('investment.project.read', 'investment_project', 'read', 'Read only linked investment project information.'),
  ('investment.report.read', 'investment_report', 'read', 'Read only financial reports for linked investment projects.'),
  ('farm.own.read', 'farm', 'read_own', 'Read farms owned or legally managed by the user.'),
  ('farm.own.create', 'farm', 'create_own', 'Submit a farm registration for owned or legally managed farms.'),
  ('engineering.project.read', 'engineering_project', 'read', 'Read engineering projects within verified assignment scope.'),
  ('engineering.project.create', 'engineering_project', 'create', 'Create an engineering project after the upstream approval gate.'),
  ('engineering.project.update', 'engineering_project', 'update', 'Update assigned engineering project working data.'),
  ('engineering.survey.read', 'engineering_survey', 'read', 'Read versioned engineering survey records.'),
  ('engineering.survey.create', 'engineering_survey', 'create', 'Create engineering survey sessions and observations.'),
  ('engineering.survey.update', 'engineering_survey', 'update', 'Update draft engineering survey sessions and observations.'),
  ('engineering.geometry.read', 'engineering_geometry', 'read', 'Read engineering geometry and model data.'),
  ('engineering.geometry.create', 'engineering_geometry', 'create', 'Prepare 2D geometry and 3D model revisions.'),
  ('engineering.geometry.update', 'engineering_geometry', 'update', 'Update draft geometry and model revisions.'),
  ('engineering.design.read', 'engineering_design', 'read', 'Read engineering design revisions.'),
  ('engineering.design.create', 'engineering_design', 'create', 'Prepare engineering design revisions.'),
  ('engineering.design.update', 'engineering_design', 'update', 'Update draft engineering design revisions.'),
  ('engineering.design.submit', 'engineering_design', 'submit', 'Submit an engineering design revision for review.'),
  ('engineering.quantity.read', 'engineering_quantity', 'read', 'Read design-linked quantity take-off items.'),
  ('engineering.quantity.update', 'engineering_quantity', 'update', 'Prepare and update quantity take-off items.'),
  ('engineering.cost.read', 'engineering_cost', 'read', 'Read resource-based AHSP and RAB revisions.'),
  ('engineering.cost.prepare', 'engineering_cost', 'prepare', 'Prepare resource-based AHSP and RAB revisions.'),
  ('engineering.deliverable.read', 'engineering_deliverable', 'read', 'Read assigned engineering deliverables.'),
  ('engineering.deliverable.export', 'engineering_deliverable', 'export', 'Export assigned engineering deliverables.'),
  ('engineering.review', 'engineering', 'review', 'Review technical engineering submissions within assigned scope.'),
  ('engineering.approve', 'engineering', 'approve', 'Approve a technical engineering revision at organisation level.') 
on conflict (permission_key) do nothing;

-- Baseline permission mapping. These rows do not grant access until RLS
-- policies and the trusted authorization lookup are separately implemented.
insert into public.role_permissions (role_key, permission_key)
values
  ('app_admin', 'application.support'),
  ('micra_director', 'farm.read'),
  ('micra_director', 'baseline.read'),
  ('micra_director', 'baseline.review'),
  ('micra_director', 'baseline.approve'),
  ('micra_director', 'retrofit.read'),
  ('micra_director', 'cluster.read'),
  ('micra_director', 'zone.read'),
  ('micra_director', 'zone.readiness.review'),
  ('micra_director', 'zone.readiness.approve'),
  ('micra_director', 'finance.read'),
  ('micra_director', 'finance.budget.approve'),
  ('micra_director', 'finance.report.approve'),
  ('micra_finance', 'farm.read'),
  ('micra_finance', 'baseline.read'),
  ('micra_finance', 'retrofit.read'),
  ('micra_finance', 'cluster.read'),
  ('micra_finance', 'zone.read'),
  ('micra_finance', 'finance.read'),
  ('micra_finance', 'finance.transaction.review'),
  ('micra_finance', 'finance.budget.review'),
  ('cluster_manager', 'farm.read'),
  ('cluster_manager', 'baseline.read'),
  ('cluster_manager', 'baseline.review'),
  ('cluster_manager', 'retrofit.read'),
  ('cluster_manager', 'cluster.read'),
  ('cluster_manager', 'cluster.manage'),
  ('cluster_manager', 'cluster.operations.manage'),
  ('cluster_manager', 'zone.read'),
  ('cluster_manager', 'zone.readiness.review'),
  ('cluster_manager', 'finance.read'),
  ('cluster_manager', 'finance.budget.review'),
  ('cluster_ops_officer', 'farm.read'),
  ('cluster_ops_officer', 'baseline.read'),
  ('cluster_ops_officer', 'retrofit.read'),
  ('cluster_ops_officer', 'retrofit.create'),
  ('cluster_ops_officer', 'retrofit.update'),
  ('cluster_ops_officer', 'cluster.read'),
  ('cluster_ops_officer', 'cluster.operations.manage'),
  ('cluster_ops_officer', 'zone.read'),
  ('cluster_finance', 'farm.read'),
  ('cluster_finance', 'baseline.read'),
  ('cluster_finance', 'retrofit.read'),
  ('cluster_finance', 'cluster.read'),
  ('cluster_finance', 'finance.read'),
  ('cluster_finance', 'finance.transaction.create'),
  ('cluster_finance', 'finance.transaction.update'),
  ('zone_head', 'farm.read'),
  ('zone_head', 'baseline.read'),
  ('zone_head', 'retrofit.read'),
  ('zone_head', 'cluster.read'),
  ('zone_head', 'zone.read'),
  ('zone_head', 'zone.manage'),
  ('zone_head', 'zone.operations.manage'),
  ('zone_head', 'zone.readiness.review'),
  ('zone_head', 'finance.read'),
  ('zone_operator', 'farm.read'),
  ('zone_operator', 'retrofit.read'),
  ('zone_operator', 'retrofit.create'),
  ('zone_operator', 'retrofit.update'),
  ('zone_operator', 'zone.read'),
  ('zone_operator', 'zone.operations.manage'),
  ('maintenance_officer', 'farm.read'),
  ('maintenance_officer', 'retrofit.read'),
  ('maintenance_officer', 'zone.read'),
  ('maintenance_officer', 'zone.maintenance.manage'),
  ('maintenance_officer', 'finance.read'),
  ('retrofit_engineer', 'farm.read'),
  ('retrofit_engineer', 'baseline.read'),
  ('retrofit_engineer', 'baseline.create'),
  ('retrofit_engineer', 'baseline.update'),
  ('retrofit_engineer', 'retrofit.read'),
  ('retrofit_engineer', 'retrofit.create'),
  ('retrofit_engineer', 'retrofit.update'),
  ('retrofit_engineer', 'zone.read'),
  ('retrofit_engineer', 'finance.read'),
  ('investor', 'investment.project.read'),
  ('investor', 'investment.report.read'),
  ('pond_owner', 'farm.own.read'),
  ('pond_owner', 'farm.own.create'),
  ('pond_owner', 'baseline.read'),
  ('pond_owner', 'retrofit.read'),
  ('micra_director', 'engineering.project.read'),
  ('micra_director', 'engineering.design.read'),
  ('micra_director', 'engineering.deliverable.read'),
  ('micra_director', 'engineering.review'),
  ('micra_director', 'engineering.approve'),
  ('micra_finance', 'engineering.project.read'),
  ('micra_finance', 'engineering.cost.read'),
  ('cluster_manager', 'engineering.project.read'),
  ('cluster_manager', 'engineering.survey.read'),
  ('cluster_manager', 'engineering.geometry.read'),
  ('cluster_manager', 'engineering.design.read'),
  ('cluster_manager', 'engineering.quantity.read'),
  ('cluster_manager', 'engineering.cost.read'),
  ('cluster_manager', 'engineering.review'),
  ('cluster_ops_officer', 'engineering.project.read'),
  ('cluster_ops_officer', 'engineering.deliverable.read'),
  ('cluster_finance', 'engineering.project.read'),
  ('cluster_finance', 'engineering.cost.read'),
  ('zone_head', 'engineering.project.read'),
  ('zone_head', 'engineering.survey.read'),
  ('zone_head', 'engineering.geometry.read'),
  ('zone_head', 'engineering.design.read'),
  ('zone_head', 'engineering.quantity.read'),
  ('zone_head', 'engineering.cost.read'),
  ('zone_head', 'engineering.review'),
  ('zone_operator', 'engineering.project.read'),
  ('zone_operator', 'engineering.deliverable.read'),
  ('maintenance_officer', 'engineering.project.read'),
  ('maintenance_officer', 'engineering.deliverable.read'),
  ('retrofit_engineer', 'engineering.project.read'),
  ('retrofit_engineer', 'engineering.project.create'),
  ('retrofit_engineer', 'engineering.project.update'),
  ('retrofit_engineer', 'engineering.survey.read'),
  ('retrofit_engineer', 'engineering.survey.create'),
  ('retrofit_engineer', 'engineering.survey.update'),
  ('retrofit_engineer', 'engineering.geometry.read'),
  ('retrofit_engineer', 'engineering.geometry.create'),
  ('retrofit_engineer', 'engineering.geometry.update'),
  ('retrofit_engineer', 'engineering.design.read'),
  ('retrofit_engineer', 'engineering.design.create'),
  ('retrofit_engineer', 'engineering.design.update'),
  ('retrofit_engineer', 'engineering.design.submit'),
  ('retrofit_engineer', 'engineering.quantity.read'),
  ('retrofit_engineer', 'engineering.quantity.update'),
  ('retrofit_engineer', 'engineering.cost.read'),
  ('retrofit_engineer', 'engineering.cost.prepare'),
  ('retrofit_engineer', 'engineering.deliverable.read'),
  ('retrofit_engineer', 'engineering.deliverable.export')
on conflict (role_key, permission_key) do nothing;

-- RLS activation and policy enforcement are deliberately deferred to the
-- next approved workstream. This file remains design-only and must not run.

revoke all on public.role_registry, public.role_scope_types, public.permission_registry, public.role_permissions,
  public.user_role_assignments, public.user_scope_assignments,
  public.role_assignment_history from anon, authenticated;

revoke all on function public.log_role_assignment_history() from public, anon, authenticated;
revoke all on function public.prevent_overlapping_micra_roles() from public, anon, authenticated;
revoke all on function public.guard_role_assignment_update() from public, anon, authenticated;
revoke all on function public.guard_scope_assignment_update() from public, anon, authenticated;
revoke all on function public.prevent_assignment_delete() from public, anon, authenticated;
revoke all on function public.guard_scope_assignment_period() from public, anon, authenticated;
revoke all on function public.guard_role_scope_type() from public, anon, authenticated;
revoke all on function public.log_scope_assignment_history() from public, anon, authenticated;

revoke all on function public.prevent_role_history_mutation() from public, anon, authenticated;
