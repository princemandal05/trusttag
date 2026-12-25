import '../router/app_router.dart';

/// Client-side capability mirror of `functions/src/infra/rbac.ts`.
///
/// IMPORTANT: UI gating only improves UX. Every write and sensitive read is
/// re-verified on the server using Firebase Auth custom claims and Firestore
/// rules (`docs/06-SECURITY.md`).
enum AppPermission {
  walletReadOwn,
  warrantyReadIssued,
  warrantyReadBrand,
  warrantyReadAll,
  warrantyIssue,
  catalogueManage,
  authorisationRequest,
  authorisationDecide,
  businessVerify,
  claimCreate,
  claimUpdateStatus,
  auditRead,
  flagsManage,
}

const _businessPermissions = <AppPermission>{
  AppPermission.warrantyReadIssued,
  AppPermission.warrantyReadBrand,
  AppPermission.warrantyIssue,
  AppPermission.catalogueManage,
  AppPermission.authorisationRequest,
  AppPermission.authorisationDecide,
  AppPermission.claimUpdateStatus,
};

const Map<UserRole, Set<AppPermission>> _rolePermissions = {
  UserRole.signedOut: {},
  UserRole.customer: {
    AppPermission.walletReadOwn,
    AppPermission.claimCreate,
  },
  UserRole.retailer: {
    AppPermission.warrantyReadIssued,
    AppPermission.warrantyIssue,
    AppPermission.authorisationRequest,
  },
  UserRole.manufacturer: {
    AppPermission.warrantyReadBrand,
    AppPermission.catalogueManage,
    AppPermission.authorisationDecide,
    AppPermission.claimUpdateStatus,
  },
  UserRole.admin: {
    AppPermission.warrantyReadAll,
    AppPermission.businessVerify,
    AppPermission.auditRead,
    AppPermission.flagsManage,
  },
};

/// Returns true only when [role] holds [permission] and, for business
/// permissions, [isBusinessVerified] is true.
bool roleHasPermission(
  UserRole role,
  AppPermission permission, {
  bool isBusinessVerified = false,
}) {
  final allowed = _rolePermissions[role]?.contains(permission) ?? false;
  if (!allowed) return false;
  if (_businessPermissions.contains(permission)) {
    return isBusinessVerified;
  }
  return true;
}

/// Checks whether [role] is allowed to open [location] in the client router.
bool canAccessRoute(UserRole role, String location) {
  return resolveRoleRedirect(role, location) == null;
}
