export 'perm.dart';

/// `GET /User/me` — the operator plus their membership in the store resolved
/// from `X-Client-Domain`. Exactly one tenant comes back, never a list.
class Me {
  Me({
    required this.userId,
    required this.email,
    this.username,
    required this.globalRole,
    required this.isPlatformAdmin,
    this.tenant,
  });

  final String userId;
  final String email;
  final String? username;
  final String globalRole;
  final bool isPlatformAdmin;
  final TenantMembership? tenant;

  factory Me.fromJson(Map<String, dynamic> j) => Me(
        userId: '${j['userId']}',
        email: '${j['email'] ?? ''}',
        username: j['username'] as String?,
        globalRole: '${j['globalRole'] ?? ''}',
        isPlatformAdmin: j['isPlatformAdmin'] == true,
        tenant: j['tenant'] == null
            ? null
            : TenantMembership.fromJson(j['tenant'] as Map<String, dynamic>),
      );

  /// Holds an App permission (`Perm`): the platform admin and the store's Owner
  /// everything, a Member what their permission template lists.
  bool can(String key) {
    final t = tenant;

    if (t == null) return isPlatformAdmin;
    if (t.role == 'Owner' || t.fullAccess) return true;

    return t.permissions.contains(key);
  }

  /// Only an owner, or Komero's own admin, makes someone an owner.
  bool get canMakeOwner =>
      tenant == null ? isPlatformAdmin : tenant!.role == 'Owner';

  String get displayName =>
      (username != null && username!.isNotEmpty) ? username! : email;
}

class TenantMembership {
  TenantMembership({
    required this.tenantId,
    required this.role,
    required this.permissions,
    this.fullAccess = false,
  });

  final String tenantId;

  /// `Owner` or `Member`.
  final String role;

  /// The App keys of the member's permission template.
  final List<String> permissions;

  /// A member without a template may do everything.
  final bool fullAccess;

  factory TenantMembership.fromJson(Map<String, dynamic> j) => TenantMembership(
        tenantId: '${j['tenantId']}',
        role: '${j['role'] ?? 'Member'}',
        // An API from before permission templates sends no such list, and
        // decides per call.
        fullAccess: j['fullAccess'] == true || j['appPermissions'] == null,
        permissions: (j['appPermissions'] as List?)
                ?.map((e) => '$e')
                .toList(growable: false) ??
            const [],
      );
}
