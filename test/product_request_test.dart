import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/models/product.dart';

/// A product carrying everything the phone has no editor for.
Map<String, dynamic> _response({bool grouped = false}) => {
      'id': 'p1',
      'name': 'Winter jacket',
      'price': 240,
      'status': 1,
      'condition': 1,
      'isActive': true,
      'continueSellingWhenOutOfStock': true,
      'brand': {'id': 'b1', 'name': 'Acme'},
      'category': {'id': 'c1', 'name': 'Coats'},
      if (grouped) 'productGroupId': 'g1',
      'productFacetValues': [
        {'id': 'link-1', 'facetValueId': 'fv-red', 'isSelected': true},
        {'id': 'link-2', 'facetValueId': 'fv-blue', 'isSelected': false},
      ],
      'productAdditionalJson': '[{"sectionId":"rail-1"}]',
      'isSubscriptionEnabled': true,
      'subscriptionIntervalDays': [30, 60],
      'subscriptionDiscountValue': 10,
      'translations': {'Name': {'ka': 'ქურთუკი'}},
    };

void main() {
  test('an edit keeps the fields the phone cannot edit', () {
    final body = Product.fromJson(_response())
        .toRequestJson(brandId: 'b1', categoryId: 'c1');

    // Subscribe & Save, rail sections and translations are set on the web and
    // have no control on the phone; the update endpoint replaces the record,
    // so dropping them here would wipe them from the storefront.
    expect(body['isSubscriptionEnabled'], true);
    expect(body['subscriptionIntervalDays'], [30, 60]);
    expect(body['subscriptionDiscountValue'], 10);
    expect(body['productAdditionalJson'], '[{"sectionId":"rail-1"}]');
    expect(body['translations'], isNotNull);

    // The write shape carries ids, not the nested objects it was read with.
    expect(body['brandId'], 'b1');
    expect(body['categoryId'], 'c1');
    expect(body.containsKey('brand'), isFalse);
    expect(body.containsKey('category'), isFalse);

    // Pre-order survives a round trip.
    expect(body['continueSellingWhenOutOfStock'], true);
  });

  test('facets are sent in the write shape, ungrouped keeps both', () {
    final body = Product.fromJson(_response())
        .toRequestJson(brandId: 'b1', categoryId: 'c1');

    expect(body['productFacetValues'], [
      {'id': 'link-1', 'facetValueId': 'fv-red'},
      {'id': 'link-2', 'facetValueId': 'fv-blue'},
    ]);
  });

  test('a variant only sends its own values, not the group\'s', () {
    final body = Product.fromJson(_response(grouped: true))
        .toRequestJson(brandId: 'b1', categoryId: 'c1');

    // Saving the lot would give this one variant every colour in the group.
    expect(body['productFacetValues'], [
      {'id': 'link-1', 'facetValueId': 'fv-red'},
    ]);
  });

  test('a new product has no record to merge and still writes', () {
    final body = Product(
      id: '00000000-0000-0000-0000-000000000000',
      name: 'New',
      price: 10,
      status: StockStatus.inStock,
      condition: ProductCondition.isNew,
      continueSellingWhenOutOfStock: true,
    ).toRequestJson(brandId: 'b1', categoryId: 'c1', initialStock: 5);

    expect(body['productFacetValues'], isEmpty);
    expect(body['initialStock'], 5);
    expect(body['continueSellingWhenOutOfStock'], true);
  });
}
