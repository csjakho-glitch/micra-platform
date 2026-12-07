-- MICRA User Role Registry v1.0 — schema design reference only.
-- NOT a Supabase migration. NOT approved for direct execution.
-- This file documents the intended relational model for a separately reviewed migration.
-- RLS is enabled and no authenticated policies are defined here (fail-closed baseline).

begin;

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
  role_key text not null references public.role_registry(role_key) on update restrict on delete restrict,
  permission_key text not null references public.permission_registry(permission_key) on update restrict on delete restrict,
  created_at timestamptz not null default now(),
  primary key (role_key, permission_key)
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

-- RLS is enabled on all registry and assignment tables.
-- No client policies are added at this stage. Access remains fail-closed
-- until the security model, trusted assignment path, and RLS policies are approved.
alter table public.role_registry enable row level security;
alter table public.permission_registry enable row level security;
alter table public.role_permissions enable row level security;
alter table public.user_role_assignments enable row level security;
alter table public.user_scope_assignments enable row level security;
alter table public.role_assignment_history enable row level security;

-- NOTE: Role and permission seed data must be reconciled against the accepted
-- TypeScript registry before migration creation. Do not seed production from
-- this reference file.

rollback;
