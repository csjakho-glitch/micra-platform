/**
 * MICRA User Role Registry v1.1
 *
 * Canonical application-side vocabulary and baseline permission map.
 * This registry is not itself a security boundary. Runtime authorization
 * requires trusted server-side assignment and database RLS enforcement.
 */

export const ROLE_DOMAINS = {
  PLATFORM: 'platform',
  APPLICATION: 'micra_application',
  WEBSITE: 'website',
} as const;

export type RoleDomain = (typeof ROLE_DOMAINS)[keyof typeof ROLE_DOMAINS];

export const ROLE_REGISTRY = [
  { key: 'superadmin', name: 'Superadmin', domain: ROLE_DOMAINS.PLATFORM, assignableInApplication: false },
  { key: 'app_admin', name: 'Admin Aplikasi', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'micra_director', name: 'MICRA Director', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'micra_finance', name: 'MICRA Finance', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'cluster_manager', name: 'Cluster Manager', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'cluster_ops_officer', name: 'Cluster Operational Officer', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'cluster_finance', name: 'Cluster Finance', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'zone_head', name: 'Zone Head', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'zone_operator', name: 'Zone Operator', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'maintenance_officer', name: 'Maintenance Officer', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'retrofit_engineer', name: 'Retrofit Engineer', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'investor', name: 'Investor', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'pond_owner', name: 'Pond Owner', domain: ROLE_DOMAINS.APPLICATION, assignableInApplication: true },
  { key: 'web_content_admin', name: 'Admin Web Pembelajaran dan Informasi', domain: ROLE_DOMAINS.WEBSITE, assignableInApplication: false },
] as const;

export type RegisteredRole = (typeof ROLE_REGISTRY)[number]['key'];
export type MicraApplicationRole = Extract<
  (typeof ROLE_REGISTRY)[number],
  { domain: typeof ROLE_DOMAINS.APPLICATION }
>['key'];

export const PERMISSION_REGISTRY = [
  'application.support',
  'farm.read',
  'farm.create',
  'farm.update',
  'baseline.read',
  'baseline.create',
  'baseline.update',
  'baseline.review',
  'baseline.approve',
  'retrofit.read',
  'retrofit.create',
  'retrofit.update',
  'cluster.read',
  'cluster.manage',
  'cluster.operations.manage',
  'cluster.finance.manage',
  'zone.read',
  'zone.manage',
  'zone.operations.manage',
  'zone.maintenance.manage',
  'zone.readiness.review',
  'zone.readiness.approve',
  'finance.read',
  'finance.transaction.create',
  'finance.transaction.update',
  'finance.transaction.review',
  'finance.budget.review',
  'finance.budget.approve',
  'finance.report.approve',
  'investment.project.read',
  'investment.report.read',
  'farm.own.read',
  'farm.own.create',
  'engineering.project.read',
  'engineering.project.create',
  'engineering.project.update',
  'engineering.survey.read',
  'engineering.survey.create',
  'engineering.survey.update',
  'engineering.geometry.read',
  'engineering.geometry.create',
  'engineering.geometry.update',
  'engineering.design.read',
  'engineering.design.create',
  'engineering.design.update',
  'engineering.design.submit',
  'engineering.quantity.read',
  'engineering.quantity.update',
  'engineering.cost.read',
  'engineering.cost.prepare',
  'engineering.deliverable.read',
  'engineering.deliverable.export',
  'engineering.review',
  'engineering.approve',
] as const;

export type MicraPermission = (typeof PERMISSION_REGISTRY)[number];

/**
 * Baseline role-to-permission map. Every permission is additionally constrained
 * by an active role assignment, a verified scope path, and database RLS.
 */
export const ROLE_PERMISSIONS: Record<MicraApplicationRole, readonly MicraPermission[]> = {
  app_admin: ['application.support'],
  micra_director: [
    'farm.read', 'baseline.read', 'baseline.review', 'baseline.approve',
    'retrofit.read', 'cluster.read', 'zone.read', 'zone.readiness.review',
    'zone.readiness.approve', 'finance.read', 'finance.budget.approve',
    'finance.report.approve', 'engineering.project.read',
    'engineering.design.read', 'engineering.deliverable.read',
    'engineering.review', 'engineering.approve',
  ],
  micra_finance: [
    'farm.read', 'baseline.read', 'retrofit.read', 'cluster.read',
    'zone.read', 'finance.read', 'finance.transaction.review',
    'finance.budget.review', 'engineering.project.read',
    'engineering.cost.read',
  ],
  cluster_manager: [
    'farm.read', 'baseline.read', 'baseline.review', 'retrofit.read',
    'cluster.read', 'cluster.manage', 'cluster.operations.manage',
    'zone.read', 'zone.readiness.review', 'finance.read',
    'finance.budget.review', 'engineering.project.read',
    'engineering.survey.read', 'engineering.geometry.read',
    'engineering.design.read', 'engineering.quantity.read',
    'engineering.cost.read', 'engineering.review',
  ],
  cluster_ops_officer: [
    'farm.read', 'baseline.read', 'retrofit.read', 'retrofit.create',
    'retrofit.update', 'cluster.read', 'cluster.operations.manage',
    'zone.read', 'engineering.project.read', 'engineering.deliverable.read',
  ],
  cluster_finance: [
    'farm.read', 'baseline.read', 'retrofit.read', 'cluster.read',
    'finance.read', 'finance.transaction.create', 'finance.transaction.update',
    'engineering.project.read', 'engineering.cost.read',
  ],
  zone_head: [
    'farm.read', 'baseline.read', 'retrofit.read', 'cluster.read',
    'zone.read', 'zone.manage', 'zone.operations.manage',
    'zone.readiness.review', 'finance.read', 'engineering.project.read',
    'engineering.survey.read', 'engineering.geometry.read',
    'engineering.design.read', 'engineering.quantity.read',
    'engineering.cost.read', 'engineering.review',
  ],
  zone_operator: [
    'farm.read', 'retrofit.read', 'retrofit.create', 'retrofit.update',
    'zone.read', 'zone.operations.manage', 'engineering.project.read',
    'engineering.deliverable.read',
  ],
  maintenance_officer: [
    'farm.read', 'retrofit.read', 'zone.read', 'zone.maintenance.manage',
    'finance.read', 'engineering.project.read', 'engineering.deliverable.read',
  ],
  retrofit_engineer: [
    'farm.read', 'baseline.read', 'baseline.create', 'baseline.update',
    'retrofit.read', 'retrofit.create', 'retrofit.update', 'zone.read',
    'engineering.project.read', 'engineering.project.create',
    'engineering.project.update', 'engineering.survey.read',
    'engineering.survey.create', 'engineering.survey.update',
    'engineering.geometry.read', 'engineering.geometry.create',
    'engineering.geometry.update', 'engineering.design.read',
    'engineering.design.create', 'engineering.design.update',
    'engineering.design.submit', 'engineering.quantity.read',
    'engineering.quantity.update', 'engineering.cost.read',
    'engineering.cost.prepare', 'engineering.deliverable.read',
    'engineering.deliverable.export', 'finance.read',
  ],
  investor: ['investment.project.read', 'investment.report.read'],
  pond_owner: ['farm.own.read', 'farm.own.create', 'baseline.read', 'retrofit.read'],
};

export const ROLE_SCOPE_TYPES: Record<MicraApplicationRole, readonly ScopeType[]> = {
  app_admin: ['organisation'],
  micra_director: ['organisation'],
  micra_finance: ['organisation'],
  cluster_manager: ['cluster'],
  cluster_ops_officer: ['cluster'],
  cluster_finance: ['cluster'],
  zone_head: ['zone'],
  zone_operator: ['zone'],
  maintenance_officer: ['asset'],
  retrofit_engineer: ['farm', 'zone', 'project'],
  investor: ['investment'],
  pond_owner: ['farm'],
};

export const LEGACY_ROLE_MAPPING = {
  admin: 'app_admin',
  surveyor: 'retrofit_engineer',
  verifier: 'micra_director',
} as const;

export type ScopeType =
  | 'organisation'
  | 'cluster'
  | 'zone'
  | 'farm'
  | 'project'
  | 'investment'
  | 'asset';

export type UserRoleAssignment = {
  id: string;
  user_id: string;
  role_key: MicraApplicationRole;
  assigned_by: string;
  effective_from: string;
  effective_until: string | null;
  revoked_at: string | null;
  revoked_by: string | null;
  revoke_reason: string | null;
  reason: string;
};

export type UserScopeAssignment = {
  id: string;
  role_assignment_id: string;
  scope_type: ScopeType;
  scope_id: string;
  assigned_by: string;
  effective_from: string;
  effective_until: string | null;
  revoked_at: string | null;
  revoked_by: string | null;
  revoke_reason: string | null;
  reason: string;
};

export type RoleAssignmentHistoryEvent = {
  id: string;
  event_type: 'role_granted' | 'role_revoked' | 'scope_granted' | 'scope_revoked';
  assignment_id: string | null;
  scope_assignment_id: string | null;
  user_id: string;
  actor_user_id: string;
  actor_role_key: 'micra_director';
  reason: string;
  before_state: Record<string, unknown> | null;
  after_state: Record<string, unknown>;
  request_id: string | null;
  source: 'trusted_server';
  created_at: string;
};

export function isMicraApplicationRole(role: string): role is MicraApplicationRole {
  return ROLE_REGISTRY.some(
    (item) => item.key === role && item.domain === ROLE_DOMAINS.APPLICATION,
  );
}

export function hasPermission(
  role: MicraApplicationRole,
  permission: MicraPermission,
): boolean {
  return ROLE_PERMISSIONS[role].includes(permission);
}
