import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/features/products/product_bulk_bar.dart';
import 'package:komero_mobile/src/models/product.dart';

/// Two things here can quietly reprice a whole catalog: what the typed number
/// is allowed to mean, and the shape of the body `Product/bulk-update` gets.
void main() {
  group('bulkPriceValue', () {
    test('reads a comma as a decimal point', () {
      expect(bulkPriceValue('12,5', BulkPriceMode.set), 12.5);
      expect(bulkPriceValue(' -10 ', BulkPriceMode.percent), -10);
    });

    test('refuses what cannot be applied', () {
      // Nothing to apply.
      expect(bulkPriceValue('', BulkPriceMode.percent), isNull);
      expect(bulkPriceValue('abc', BulkPriceMode.amount), isNull);
      // A no-op change.
      expect(bulkPriceValue('0', BulkPriceMode.percent), isNull);
      expect(bulkPriceValue('0', BulkPriceMode.amount), isNull);
      // Free, or worse than free.
      expect(bulkPriceValue('-100', BulkPriceMode.percent), isNull);
      expect(bulkPriceValue('-120', BulkPriceMode.percent), isNull);
      expect(bulkPriceValue('-1', BulkPriceMode.set), isNull);
    });

    test('a flat price of zero is a price', () {
      expect(bulkPriceValue('0', BulkPriceMode.set), 0);
    });
  });

  group('BulkProductChange', () {
    test('carries exactly one change', () {
      expect(BulkProductChange.visibility(false).toJson(), {'isActive': false});
      expect(BulkProductChange.category('c1').toJson(), {'categoryId': 'c1'});
      expect(BulkProductChange.price(BulkPriceMode.percent, -10).toJson(), {
        'price': {'mode': 'percent', 'value': -10},
      });
    });
  });
}
