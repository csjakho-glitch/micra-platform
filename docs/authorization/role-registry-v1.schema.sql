-- MICRA User Role Registry v1.0 — schema design reference only.
-- NOT a Supabase migration. Do not execute directly.
-- Convert to a reviewed migration using the Supabase CLI only after approval.
-- This design intentionally grants no direct client access and defines no
-- authenticated RLS policies. The tables therefore remain fail-closed.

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

create table public.user_role_assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  role_key text not null,
  role_domain text not null default 'micra_application'
    check (role_domain = 'micra_application'),
  assigned_by uuid references auth.users(id) on delete set null,
  effective_from timestamptz not null default now(),
  effective_until timestamptz,
  is_active boolean not null default true,
  revoked_at timestamptz,
  reason text,
  created_at timestamptz not null default now(),
  foreign key (role_key, role_domain)
    references public.role_registry(role_key, domain)
    on update restrict on delete restrict,
  check (effective_until is null or effective_until > effective_from),
  check (not is_active or revoked_at is null)
);

-- Database-enforced: one active MICRA Application role per user.
create unique index user_role_assignments_one_active_role_per_user
  on public.user_role_assignments(user_id)
  where is_active = true;

create index user_role_assignments_user_history
  on public.user_role_assignments(user_id, created_at desc);

create table public.user_scope_assignments (
  id uuid primary key default gen_random_uuid(),
  role_assignment_id uuid not null
    references public.user_role_assignments(id) on delete restrict,
  scope_type text not null check (
    scope_type in ('organisation', 'cluster', 'zone', 'farm', 'project', 'investment', 'asset')
  ),
  scope_id text not null,
  assigned_by uuid references auth.users(id) on delete set null,
  effective_from timestamptz not null default now(),
  effective_until timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check (effective_until is null or effective_until > effective_from)
);

create unique index user_scope_assignments_unique_active_scope
  on public.user_scope_assignments(role_assignment_id, scope_type, scope_id)
  where is_active = true;

create table public.role_assignment_history (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (
    event_type in (
      'role_assigned', 'role_changed', 'role_revoked',
      'scope_assigned', 'scope_changed', 'scope_revoked'
    )
  ),
  assignment_id uuid,
  user_id uuid not null references auth.users(id) on delete restrict,
  previous_role_key text,
  new_role_key text,
  scope_type text,
  scope_id text,
  actor_user_id uuid references auth.users(id) on delete set null,
  reason text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index role_assignment_history_user_timeline
  on public.role_assignment_history(user_id, created_at desc);

-- Append-only audit event for role assignment insert / role change / revocation.
create function public.log_role_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_event text;
  v_user_id uuid;
  v_assignment_id uuid;
  v_previous_role text;
  v_new_role text;
  v_reason text;
begin
  if tg_op = 'INSERT' then
    v_event := 'role_assigned';
    v_user_id := new.user_id;
    v_assignment_id := new.id;
    v_new_role := new.role_key;
    v_reason := new.reason;
  elsif tg_op = 'UPDATE' then
    if old.role_key is distinct from new.role_key then
      v_event := 'role_changed';
    elsif old.is_active and not new.is_active then
      v_event := 'role_revoked';
    else
      return new;
    end if;
    v_user_id := new.user_id;
    v_assignment_id := new.id;
    v_previous_role := old.role_key;
    v_new_role := new.role_key;
    v_reason := new.reason;
  else
    return old;
  end if;

  insert into public.role_assignment_history (
    event_type, assignment_id, user_id, previous_role_key,
    new_role_key, actor_user_id, reason, details
  ) values (
    v_event, v_assignment_id, v_user_id, v_previous_role,
    v_new_role, auth.uid(), v_reason,
    jsonb_build_object('source_table', tg_table_name, 'operation', tg_op)
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create trigger user_role_assignments_history
after insert or update on public.user_role_assignments
for each row execute function public.log_role_assignment_history();

-- Append-only audit event for scope assignment insert / change / revocation.
create function public.log_scope_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_event text;
  v_assignment_id uuid;
  v_user_id uuid;
  v_scope_type text;
  v_scope_id text;
  v_reason text;
begin
  if tg_op = 'INSERT' then
    v_event := 'scope_assigned';
    v_assignment_id := new.role_assignment_id;
    v_scope_type := new.scope_type;
    v_scope_id := new.scope_id;
  elsif tg_op = 'UPDATE' then
    if old.scope_type is distinct from new.scope_type
       or old.scope_id is distinct from new.scope_id then
      v_event := 'scope_changed';
    elsif old.is_active and not new.is_active then
      v_event := 'scope_revoked';
    else
      return new;
    end if;
    v_assignment_id := new.role_assignment_id;
    v_scope_type := new.scope_type;
    v_scope_id := new.scope_id;
  elsif tg_op = 'DELETE' then
    v_event := 'scope_revoked';
    v_assignment_id := old.role_assignment_id;
    v_scope_type := old.scope_type;
    v_scope_id := old.scope_id;
  end if;

  select user_id into v_user_id
  from public.user_role_assignments
  where id = v_assignment_id;

  insert into public.role_assignment_history (
    event_type, assignment_id, user_id, scope_type, scope_id,
    actor_user_id, details
  ) values (
    v_event, v_assignment_id, v_user_id, v_scope_type, v_scope_id,
    auth.uid(),
    jsonb_build_object('source_table', tg_table_name, 'operation', tg_op)
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create trigger user_scope_assignments_history
after insert or update or delete on public.user_scope_assignments
for each row execute function public.log_scope_assignment_history();

-- Functions are trigger-only; prevent direct invocation by API roles.
revoke all on function public.log_role_assignment_history() from public, anon, authenticated;
revoke all on function public.log_scope_assignment_history() from public, anon, authenticated;

-- Database-generated history; callers cannot write audit events directly.
create function public.log_role_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $
declare
  v_event text;
  v_user_id uuid;
  v_assignment_id uuid;
  v_previous_role text;
  v_new_role text;
  v_reason text;
begin
  if tg_op = 'INSERT' then
    v_event := 'role_assigned';
    v_user_id := new.user_id;
    v_assignment_id := new.id;
    v_new_role := new.role_key;
    v_reason := new.reason;
  elsif tg_op = 'UPDATE' then
    if old.role_key is distinct from new.role_key then
      v_event := 'role_changed';
    elsif old.is_active and not new.is_active then
      v_event := 'role_revoked';
    else
      return new;
    end if;
    v_user_id := new.user_id;
    v_assignment_id := new.id;
    v_previous_role := old.role_key;
    v_new_role := new.role_key;
    v_reason := new.reason;
  else
    return old;
  end if;

  insert into public.role_assignment_history (
    event_type, assignment_id, user_id, previous_role_key,
    new_role_key, actor_user_id, reason, details
  ) values (
    v_event, v_assignment_id, v_user_id, v_previous_role,
    v_new_role, auth.uid(), v_reason,
    jsonb_build_object('source_table', tg_table_name, 'operation', tg_op)
  );

  return new;
end;
$;

create trigger user_role_assignments_history
after insert or update on public.user_role_assignments
for each row execute function public.log_role_assignment_history();

create function public.log_scope_assignment_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $
declare
  v_event text;
  v_role_assignment_id uuid;
  v_user_id uuid;
  v_scope_type text;
  v_scope_id text;
begin
  if tg_op = 'INSERT' then
    v_event := 'scope_assigned';
    v_role_assignment_id := new.role_assignment_id;
    v_scope_type := new.scope_type;
    v_scope_id := new.scope_id;
  elsif tg_op = 'UPDATE' then
    if old.scope_type is distinct from new.scope_type
       or old.scope_id is distinct from new.scope_id then
      v_event := 'scope_changed';
    elsif old.is_active and not new.is_active then
      v_event := 'scope_revoked';
    else
      return new;
    end if;
    v_role_assignment_id := new.role_assignment_id;
    v_scope_type := new.scope_type;
    v_scope_id := new.scope_id;
  elsif tg_op = 'DELETE' then
    v_event := 'scope_revoked';
    v_role_assignment_id := old.role_assignment_id;
    v_scope_type := old.scope_type;
    v_scope_id := old.scope_id;
  end if;

  select user_id into v_user_id
  from public.user_role_assignments
  where id = v_role_assignment_id;

  insert into public.role_assignment_history (
    event_type, assignment_id, user_id, scope_type, scope_id,
    actor_user_id, details
  ) values (
    v_event, v_role_assignment_id, v_user_id, v_scope_type, v_scope_id,
    auth.uid(),
    jsonb_build_object('source_table', tg_table_name, 'operation', tg_op)
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$;

create trigger user_scope_assignments_history
after insert or update or delete on public.user_scope_assignments
for each row execute function public.log_scope_assignment_history();

-- Make history append-only for all ordinary database roles.
create function public.prevent_role_history_mutation()
returns trigger
language plpgsql
set search_path = pg_catalog
as $
begin
  raise exception 'role_assignment_history is append-only';
end;
$;

create trigger role_assignment_history_append_only
before update or delete on public.role_assignment_history
for each row execute function public.prevent_role_history_mutation();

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
  ('farm.own.create', 'farm', 'create_own', 'Submit a farm registration for owned or legally managed farms.')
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
  ('pond_owner', 'retrofit.read')
on conflict (role_key, permission_key) do nothing;

-- RLS is enabled on every registry / assignment table. No client policies
-- or client grants are included. Define policies only after the profile
-- hardening and trusted assignment path are approved.
alter table public.role_registry enable row level security;
alter table public.permission_registry enable row level security;
alter table public.role_permissions enable row level security;
alter table public.user_role_assignments enable row level security;
alter table public.user_scope_assignments enable row level security;
alter table public.role_assignment_history enable row level security;

revoke all on public.role_registry, public.permission_registry, public.role_permissions,
  public.user_role_assignments, public.user_scope_assignments,
  public.role_assignment_history from anon, authenticated;

revoke all on function public.log_role_assignment_history() from public, anon, authenticated;
revoke all on function public.log_scope_assignment_history() from public, anon, authenticated;

revoke all on function public.prevent_role_history_mutation() from public, anon, authenticated;
