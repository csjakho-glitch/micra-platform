# MICRA profiles Security Hardening — Audit & Design

**Status:** AUDIT COMPLETE / DESIGN ONLY / NOT APPROVED FOR EXECUTION  
**Target:** Supabase project `fenextlufbesfclptjui`  
**Repository branch reviewed:** `rebuild/module-a-mvp`

## 1. Read-only findings

The current `public.profiles` table has RLS enabled and contains:
- `id` (UUID, FK to `auth.users.id`)
- `full_name`
- `role` (legacy enum: `admin`, `surveyor`, `verifier`)
- `active`
- `created_at`, `updated_at`

The authenticated database role currently has table-level privileges including SELECT, INSERT, UPDATE and DELETE. Column-level inspection confirms UPDATE is granted on `id`, `full_name`, `role`, `active`, `created_at` and `updated_at`.

Current policies:
- SELECT: own profile, or users whose current legacy role is `verifier` / `admin`.
- UPDATE: `id = auth.uid()` in both USING and WITH CHECK.

The UPDATE policy restricts which row can be updated, but does not restrict which columns can be changed. Therefore self-updates can include sensitive columns such as `role`, `active` and `id`, subject to the remaining database constraints.

The `get_my_role()` function is SECURITY DEFINER with `search_path=public`; EXECUTE was observed for `authenticated`, `postgres` and `service_role`. Its body and dependency graph must be reviewed before replacing the legacy authorization lookup.

## 2. Risk

**P0 / Critical — potential self-service privilege escalation.**

A signed-in user may be able to modify their own role or active status through the current profile update path. The UI is not a security boundary. The current policy does not provide column-level protection.

## 3. Target control design

1. Authenticated users may read only the profile rows permitted by the approved profile-read policy.
2. Authenticated users may update only `full_name` through the ordinary profile-edit path.
3. Authenticated users may not directly INSERT, DELETE, or update `id`, `role`, `active`, `created_at`, or `updated_at`.
4. Role and active-state changes must use a trusted administrative mechanism with an authenticated actor, reason, timestamp and audit event.
5. The role registry and role assignments become the authorization source after a separately approved cutover. The legacy `profiles.role` must not remain an independent authorization authority.
6. Any SECURITY DEFINER function retained for authorization must have a fixed safe search_path, a narrow body, explicit caller checks, and narrowly granted EXECUTE privileges. Prefer SECURITY INVOKER where possible.

## 4. Proposed remediation sequence — not executed

1. Inventory all profile reads/writes in the application and identify any legitimate INSERT/DELETE dependency.
2. Confirm the supported profile-edit contract (normally `full_name` only).
3. Prepare a reviewed migration that revokes broad authenticated table privileges, grants only the required SELECT and column-level UPDATE, and preserves the required RLS row policy.
4. Move role/active administration to the trusted role-assignment workflow.
5. Review or retire `get_my_role()` after the role registry is ready; do not silently map old policy strings to new roles.
6. Run negative tests for self-update of role, active, id, timestamps, INSERT and DELETE, plus positive tests for full_name update and permitted profile reads.
7. Verify login, dashboard, profile editing, RLS and all affected workflows before any deployment.

## 5. Approval boundary

This document is a design artifact only. It does not execute SQL, alter policies, change grants, modify Supabase, or deploy code. No remediation should be applied until the owner explicitly approves the exact migration and target environment.

## 6. Related Supabase finding

The read-only table inventory also reports `public.spatial_ref_sys` with RLS disabled. Do not enable RLS automatically: confirm whether this PostGIS reference table needs client Data API exposure and define the intended access policy first.
