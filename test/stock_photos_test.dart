import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/product.dart';

void main() {
  group('StockPhoto', () {
    test('reads the row the stock-photo endpoints answer with', () {
      final photo = StockPhoto.fromJson({
        'id': 'sp1',
        'url': 'https://img.komero.ge/stock/1.webp',
        'displayOrder': '2',
      });

      expect(photo.id, 'sp1');
      expect(photo.url, 'https://img.komero.ge/stock/1.webp');
      expect(photo.displayOrder, 2);
    });
  });

  group('BarcodeLookup', () {
    test('carries the scan\'s stock photos, first one first', () {
      final found = BarcodeLookup.fromJson({
        'productId': 'p1',
        'name': 'Box',
        'stockPhotos': ['https://x/1.webp', 'https://x/2.webp'],
      });

      expect(found.stockPhotos, ['https://x/1.webp', 'https://x/2.webp']);
    });

    test('reads as empty on a backend that does not send the field yet', () {
      expect(BarcodeLookup.fromJson({'productId': 'p1'}).stockPhotos, isEmpty);
    });
  });
}
