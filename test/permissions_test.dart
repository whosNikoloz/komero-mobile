import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/src/models/me.dart';

Me _me(Map<String, dynamic>? tenant, {bool admin = false}) => Me.fromJson({
      'userId': 'u1',
      'email': 'a@b.ge',
      'globalRole': 'Client',
      'isPlatformAdmin': admin,
      'tenant': tenant,
    });

void main() {
  test('a member holds what the App list of their template says', () {
    final me = _me({
      'tenantId': 't1',
      'role': 'Member',
      'fullAccess': false,
      'webPermissions': ['orders.view', 'orders.refund'],
      'appPermissions': ['orders.view'],
      // The old keys older builds read; not for this one.
      'permissions': ['products.manage'],
    });

    expect(me.can(Perm.ordersView), isTrue);
    expect(me.can(Perm.ordersRefund), isFalse);
    expect(me.can(Perm.productsView), isFalse);
    expect(me.canMakeOwner, isFalse);
  });

  test('an owner and a member without a template hold everything', () {
    final owner = _me({'tenantId': 't1', 'role': 'Owner', 'appPermissions': []});
    final full = _me({
      'tenantId': 't1',
      'role': 'Member',
      'fullAccess': true,
      'appPermissions': [],
    });

    expect(owner.can(Perm.usersManage), isTrue);
    expect(owner.canMakeOwner, isTrue);
    expect(full.can(Perm.usersManage), isTrue);
    expect(full.canMakeOwner, isFalse);
  });

  test('the platform admin needs no membership; a stranger holds nothing', () {
    expect(_me(null, admin: true).can(Perm.ordersView), isTrue);
    expect(_me(null).can(Perm.ordersView), isFalse);
  });
}
