-- Isolated local-only compatibility bootstrap. Never run against Supabase.
-- Run as a local PostgreSQL superuser in a disposable database.
do $roles$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin; end if;
end
$roles$;
create schema if not exists auth;
create table if not exists auth.users (
  id uuid primary key,
  email text unique
);
insert into auth.users(id,email) values
 ('00000000-0000-0000-0000-000000000001','engineer@example.invalid'),
 ('00000000-0000-0000-0000-000000000002','director@example.invalid'),
 ('00000000-0000-0000-0000-000000000003','reviewer@example.invalid')
on conflict (id) do nothing;
