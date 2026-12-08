/**
 * Server-side policy primitive for the Retrofit Engineering Machine.
 *
 * This function is deliberately pure. The caller must load assignments and
 * resolve the project's canonical domain path from trusted server-side data.
 * Never pass client-supplied scope paths into this function.
 */
import {
  ROLE_SCOPE_TYPES,
  hasPermission,
  type MicraApplicationRole,
  type MicraPermission,
  type ScopeType,
  type UserRoleAssignment,
  type UserScopeAssignment,
} from '@/lib/micra/role-registry';

export type EngineeringScopePath = {
  projectId: string;
  farmId: string;
  zoneId: string | null;
  clusterId: string | null;
  organisationId: string | null;
};

export type EngineeringAuthorizationInput = {
  actorUserId: string;
  roleAssignment: UserRoleAssignment;
  scopeAssignments: readonly UserScopeAssignment[];
  permission: MicraPermission;
  target: EngineeringScopePath;
  at?: Date;
};

export type EngineeringAuthorizationResult =
  | { allowed: true; role: MicraApplicationRole; matchedScope: ScopeType; matchedScopeId: string }
  | { allowed: false; reason: 'wrong_subject' | 'inactive_role' | 'permission_denied' | 'scope_missing' | 'scope_inactive' | 'scope_unmatched' };

function isEffective(
  startsAt: string,
  endsAt: string | null,
  revokedAt: string | null,
  at: Date,
): boolean {
  const instant = at.getTime();
  const start = Date.parse(startsAt);
  const end = endsAt === null ? Number.POSITIVE_INFINITY : Date.parse(endsAt);
  const revoked = revokedAt === null ? Number.POSITIVE_INFINITY : Date.parse(revokedAt);

  return Number.isFinite(start) && instant >= start && instant < end && instant < revoked;
}

function targetScopeIds(target: EngineeringScopePath): Partial<Record<ScopeType, string>> {
  return {
    project: target.projectId,
    farm: target.farmId,
    ...(target.zoneId ? { zone: target.zoneId } : {}),
    ...(target.clusterId ? { cluster: target.clusterId } : {}),
    ...(target.organisationId ? { organisation: target.organisationId } : {}),
  };
}

/**
 * Authorizes one engineering action against a server-resolved project path.
 * Scope inheritance is exact: a farm/zone/cluster grant matches only when its
 * ID occurs in the resolved target path. Missing parent IDs fail closed.
 */
export function authorizeEngineeringAction(
  input: EngineeringAuthorizationInput,
): EngineeringAuthorizationResult {
  const at = input.at ?? new Date();
  const assignment = input.roleAssignment;

  if (assignment.user_id !== input.actorUserId) {
    return { allowed: false, reason: 'wrong_subject' };
  }

  if (!isEffective(assignment.effective_from, assignment.effective_until, assignment.revoked_at, at)) {
    return { allowed: false, reason: 'inactive_role' };
  }

  if (!hasPermission(assignment.role_key, input.permission)) {
    return { allowed: false, reason: 'permission_denied' };
  }

  const allowedScopeTypes = ROLE_SCOPE_TYPES[assignment.role_key];
  const targetIds = targetScopeIds(input.target);
  const linkedAssignments = input.scopeAssignments.filter(
    (scope) => scope.role_assignment_id === assignment.id,
  );

  if (linkedAssignments.length === 0) {
    return { allowed: false, reason: 'scope_missing' };
  }

  let hadEffectiveScope = false;
  for (const scope of linkedAssignments) {
    if (!allowedScopeTypes.includes(scope.scope_type)) continue;
    if (!isEffective(scope.effective_from, scope.effective_until, scope.revoked_at, at)) continue;
    hadEffectiveScope = true;
    const targetId = targetIds[scope.scope_type];
    if (targetId && targetId === scope.scope_id) {
      return {
        allowed: true,
        role: assignment.role_key,
        matchedScope: scope.scope_type,
        matchedScopeId: scope.scope_id,
      };
    }
  }

  return hadEffectiveScope
    ? { allowed: false, reason: 'scope_unmatched' }
    : { allowed: false, reason: 'scope_inactive' };
}
