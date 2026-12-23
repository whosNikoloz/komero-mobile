import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/data/admin_repositories.dart';

void main() {
  group('Customer', () {
    test('falls back from name to e-mail to id', () {
      Customer of(Map<String, dynamic> j) => Customer.fromJson(j);

      expect(of({'firstName': 'ნიკა', 'lastName': 'ქობაიძე'}).name, 'ნიკა ქობაიძე');
      expect(of({'email': 'x@komero.ge'}).name, 'x@komero.ge');
      expect(of({'id': 'c1'}).name, 'c1');
    });

    test('reads the figures the list ranks on', () {
      final c = Customer.fromJson({
        'id': 'c1',
        'ordersCount': 4,
        'totalSpent': 820.5,
        'joinDate': '2026-02-03T10:00:00Z',
      });

      expect(c.ordersCount, 4);
      expect(c.totalSpent, 820.5);
      expect(c.joinDate?.year, 2026);
    });
  });

  group('Operator', () {
    test('an owner needs no template', () {
      final op = Operator.fromJson({
        'userId': 'u1',
        'email': 'owner@komero.ge',
        'role': 'Owner',
      });

      expect(op.isOwner, isTrue);
      expect(op.isActive, isTrue);
      expect(op.displayName, 'owner@komero.ge');
    });

    test('a member keeps its template and its username', () {
      final op = Operator.fromJson({
        'userId': 'u2',
        'email': 'staff@komero.ge',
        'username': 'Nika',
        'isActive': false,
        'role': 'Member',
        'permissionTemplateId': 't1',
        'permissionTemplateName': 'Seller',
      });

      expect(op.isOwner, isFalse);
      expect(op.isActive, isFalse);
      expect(op.displayName, 'Nika');
      expect(op.templateId, 't1');
      expect(op.templateName, 'Seller');
    });
  });

  group('ShippingZone', () {
    final zone = ShippingZone.fromJson({
      'id': 'z1',
      'name': 'Tbilisi',
      'cities': 'Tbilisi',
      'isActive': true,
      'sortOrder': 1,
      'rules': [
        {
          'id': 'r1',
          'shippingZoneId': 'z1',
          'name': 'Standard',
          'calculationMethod': 0,
          'baseRate': 5,
          'currency': 'GEL',
          'freeShippingThreshold': 100,
          'estimatedDeliveryDays': 2,
          'priority': 1,
          'isActive': true,
        },
        {
          'id': 'r2',
          'shippingZoneId': 'z1',
          'name': 'Express',
          'calculationMethod': 1,
          'baseRate': 12,
          'ratePerKg': 1.5,
          'currency': 'GEL',
          'priority': 2,
          'isActive': false,
        },
      ],
    });

    test('quotes the cheapest active rule, not the cheapest rule', () {
      expect(zone.fromRate, 5);

      final onlyExpensiveActive = ShippingZone.fromJson({
        'id': 'z2',
        'name': 'Region',
        'rules': [
          {'id': 'r3', 'baseRate': 3, 'isActive': false},
          {'id': 'r4', 'baseRate': 9, 'isActive': true},
        ],
      });

      expect(onlyExpensiveActive.fromRate, 9);
    });

    test('a zone with no rules quotes nothing rather than zero', () {
      expect(ShippingZone.fromJson({'id': 'z3'}).fromRate, isNull);
    });

    // `PUT Shipping/rules/{id}` replaces the rule, so an edit that only
    // changes the price must still send the weight maths back untouched.
    test('a rule edit carries every untouched field back', () {
      final body = zone.rules[1].toJson(baseRate: 15);

      expect(body['baseRate'], 15);
      expect(body['ratePerKg'], 1.5);
      expect(body['calculationMethod'], ShippingMethod.weight.wire);
      expect(body['currency'], 'GEL');
      expect(body['priority'], 2);
      expect(body['isActive'], isFalse);
      expect(body['shippingZoneId'], 'z1');
    });

    test('clearing the free-delivery threshold is not an edit of the price', () {
      final body = zone.rules.first.toJson(isActive: false);

      expect(body['baseRate'], 5);
      expect(body['freeShippingThreshold'], 100);
      expect(body['isActive'], isFalse);
    });

    test('a zone toggle keeps the zone it describes', () {
      final body = zone.toJson(isActive: false);

      expect(body['name'], 'Tbilisi');
      expect(body['cities'], 'Tbilisi');
      expect(body['isActive'], isFalse);
    });
  });

  group('IntegrationStatus', () {
    test('reads the type, category and switches', () {
      final i = IntegrationStatus.fromJson({
        'integrationType': 3,
        'integrationTypeName': 'BOG',
        'category': 'Payment',
        'isEnabled': true,
        'isPrimary': true,
      });

      expect(i.integrationType, 3);
      expect(i.name, 'BOG');
      expect(i.category, 'Payment');
      expect(i.isEnabled, isTrue);
      expect(i.isPrimary, isTrue);
    });

    test('takes its name and category from the metadata entry', () {
      final i = IntegrationStatus.fromJson(
        {'integrationType': 51, 'category': 8},
        {
          'name': 'GoogleOAuth',
          'displayName': 'Google OAuth',
          'categoryName': 'Authentication',
        },
      );

      expect(i.code, 'GoogleOAuth');
      expect(i.name, 'Google OAuth');
      expect(i.category, 'Authentication');
    });

    test('an absent flag is off, not null', () {
      final i = IntegrationStatus.fromJson({'integrationType': 1});

      expect(i.isEnabled, isFalse);
      expect(i.isPrimary, isFalse);
    });
  });
}
