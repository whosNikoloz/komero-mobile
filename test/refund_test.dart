import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/features/orders/order_filter.dart';
import 'package:komero_mobile/src/models/order.dart';

void main() {
  group('RefundResult.fromJson', () {
    test('reads the summary, the token and the single change', () {
      final r = RefundResult.fromJson({
        'dryRun': true,
        'summary': 'Would refund 25.00 GEL of 120.00 GEL through BOG.',
        'changes': [
          {
            'provider': 'BOG',
            'currency': 'GEL',
            'paid': 120.00,
            'alreadyRefunded': 0,
            'refundAmount': 25.00,
            'full': false,
          },
        ],
        'confirmToken': 'tok',
      });

      expect(r.dryRun, isTrue);
      expect(r.summary, contains('BOG'));
      expect(r.provider, 'BOG');
      expect(r.currency, 'GEL');
      expect(r.paid, 120.00);
      expect(r.alreadyRefunded, 0);
      expect(r.refundAmount, 25.00);
      expect(r.full, isFalse);
      expect(r.confirmToken, 'tok');
    });

    // An execute answers no confirm token and, on some gateways, no changes
    // list worth reading — the summary is still what the merchant is shown.
    test('survives a response with no changes and no token', () {
      final r = RefundResult.fromJson({'dryRun': false, 'summary': 'Refunded'});

      expect(r.confirmToken, isNull);
      expect(r.provider, '');
      expect(r.refundAmount, 0);
    });
  });

  group('company orders', () {
    Map<String, dynamic> order(Map<String, dynamic> over) => {
          'id': 'o1',
          'total': 100,
          'orderItems': const [],
          ...over,
        };

    test('a legal-entity detail carries the form, name and code', () {
      final d = OrderDetail.fromJson(order({
        'customerType': 1,
        'legalForm': 1,
        'companyName': 'Acme',
        'companyIdCode': '123456789',
      }));

      expect(d.isCompany, isTrue);
      expect(d.legalForm, LegalForm.llc);
      expect(d.companyLabel, 'შპს Acme');
      expect(d.companyIdCode, '123456789');
    });

    test('an individual order is not a company one', () {
      final d = OrderDetail.fromJson(order({'customerType': 0}));

      expect(d.isCompany, isFalse);
      expect(d.legalForm, isNull);
      expect(d.companyLabel, '');
    });

    test('the summary knows it too, so the list can filter on it', () {
      final company = OrderSummary.fromJson(order({'customerType': 1}));
      final person = OrderSummary.fromJson(order({'customerType': 0}));

      expect(const OrderFilter(onlyCompany: true).matches(company), isTrue);
      expect(const OrderFilter(onlyCompany: true).matches(person), isFalse);
      expect(const OrderFilter().matches(person), isTrue);
    });
  });

  group('RefundResult.canRefund', () {
    test('offers the refund for every gateway that supports it', () {
      for (final p in ['UnitedPayment', 'BOG', 'Flitt', 'Keepz', 'bog']) {
        expect(
          RefundResult.canRefund(provider: p, paymentStatus: 'Succeeded'),
          isTrue,
          reason: p,
        );
      }
    });

    test('a partially returned payment still has money on it', () {
      expect(
        RefundResult.canRefund(
          provider: 'Flitt',
          paymentStatus: 'PartialReturned',
        ),
        isTrue,
      );
    });

    test('hides it for gateways we cannot refund and for no gateway at all', () {
      expect(RefundResult.canRefund(provider: 'Cash'), isFalse);
      expect(RefundResult.canRefund(provider: null), isFalse);
    });

    test('hides it once the payment holds nothing', () {
      expect(
        RefundResult.canRefund(provider: 'BOG', paymentStatus: 'Returned'),
        isFalse,
      );
      expect(
        RefundResult.canRefund(provider: 'BOG', paymentStatus: 'Failed'),
        isFalse,
      );
    });

    // The order detail does not always carry a payment status; the backend is
    // the authority, so the action is offered and may answer not-refundable.
    test('leaves it on offer when the detail carries no payment status', () {
      expect(RefundResult.canRefund(provider: 'BOG'), isTrue);
      expect(
        RefundResult.canRefund(provider: 'BOG', paymentStatus: ''),
        isTrue,
      );
    });
  });
}
