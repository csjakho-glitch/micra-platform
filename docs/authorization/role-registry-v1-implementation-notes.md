# MICRA Role Registry v1.0 — Implementation Boundary & Readiness

**Branch:** `feat/user-role-registry-v1`  
**Status:** Initial implementation artifacts prepared; database cutover not authorised or performed.

## Included in this branch

- `lib/micra/role-registry.ts`: 14 role definitions, MICRA Application permission vocabulary, baseline role-to-permission mapping, legacy role mapping, scope types, and assignment/history types.
- `docs/authorization/role-registry-v1.schema.sql`: schema design reference for role registry, permission registry, role-permission mapping, user role assignments, scope assignments, and database-generated history. It is explicitly not a migration.
- `docs/security/profiles-hardening-plan.md`: read-only findings and proposed profile hardening sequence.

## Database entities in the design

| Entity | Purpose |
|---|---|
| `role_registry` | Canonical role definitions and domain separation |
| `permission_registry` | Canonical permission definitions |
| `role_permissions` | Role-to-permission mapping |
| `user_role_assignments` | One active MICRA Application role per user |
| `user_scope_assignments` | Explicit organisation / cluster / zone / farm / project / investment / asset scope |
| `role_assignment_history` | Append-only role and scope assignment event history |

## Important implementation boundaries

1. `superadmin` and `web_content_admin` are registry entries for domain separation; neither can be assigned through `user_role_assignments`.
2. No application role currently receives a permission to grant or revoke other users' roles. The role-assignment authority is still an open governance decision.
3. The TypeScript permission helper is for UI and application consistency only. Database RLS and trusted database-side checks must enforce all data access.
4. The schema reference deliberately enables RLS and defines no authenticated policies or client grants. It is fail-closed and is not ready for application runtime access.
5. The scope model uses `scope_type + scope_id` because current domain tables do not yet provide a unified foreign-key target. Before RLS activation, each scope must be validated against its authoritative domain record; orphan or cross-tenant scope IDs must be rejected.
6. Temporary assignments need a lifecycle process that deactivates an assignment when its end date is reached. The partial unique index enforces one active assignment but does not itself schedule expiry.
7. Role and scope history is written by database triggers. The trusted assignment path still needs to be designed and tested so actor identity is always attributable.
8. No legacy role policy should be string-replaced. The old `profiles.role` authorization path must be retired only after profile hardening, registry data reconciliation, RLS migration, and negative access tests are approved.

## Required sequence before runtime activation

1. Approve and apply the separate `profiles` security hardening migration.
2. Review this schema reference and create a proper versioned migration through the Supabase CLI workflow.
3. Validate role/permission seeds against this TypeScript registry.
4. Add trusted assignment and scope-management operations with actor attribution.
5. Define and test RLS policies for every registry and business table.
6. Reconcile legacy users and role assignments without losing identity or history.
7. Run the role/scope acceptance tests in a non-production environment.
8. Only then plan production rollout, separately and with explicit approval.

## Not performed

- No SQL executed.
- No Supabase table, enum, grant, policy, function, or trigger changed.
- No Supabase branch created.
- No Production changes.
- No pull request created, merged, or deployed.
- Existing PR #6 was not modified.
