import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/models/inventory.dart';

/// Answers like the server: every row that matches at ANY branch, paged.
class _FakeApi extends KomeroApi {
  _FakeApi(this.rows) : super(SessionController());

  final List<Map<String, dynamic>> rows;
  final queries = <Map<String, dynamic>>[];

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    queries.add(query!);

    final page = query['page'] as int;
    final size = query['pageSize'] as int;

    return {
          'items': rows.skip((page - 1) * size).take(size).toList(),
          'total': rows.length,
          'page': page,
          'pageSize': size,
        }
        as T;
  }
}

Map<String, dynamic> _row(String id, List<int> available) => {
  'productId': id,
  'name': id,
  'cells': [
    for (final (i, n) in available.indexed)
      {'locationId': 'l$i', 'hasRow': true, 'quantity': n, 'available': n},
  ],
};

void main() {
  test('with no branch picked, a status is judged by the total', () async {
    final api = _FakeApi([
      _row('elsewhere', [66, 0]),
      for (var i = 0; i < 260; i++) _row('gone$i', [0, 0]),
      _row('few', [3, 0]),
      _row('spread', [6, 6]),
    ]);
    final repo = InventoryRepository(api);

    final out = await repo.stockOverview(status: StockStatusFilter.out);
    expect(out.total, 260);
    expect(out.data, hasLength(50));
    expect(out.data.first.productId, 'gone0');

    final last = await repo.stockOverview(
      status: StockStatusFilter.out,
      page: 6,
    );
    expect(last.data, hasLength(10));
    expect(last.hasMore, isFalse);

    final low = await repo.stockOverview(status: StockStatusFilter.low);
    expect([for (final r in low.data) r.productId], ['few']);
    expect(api.queries.last['threshold'], 5);

    final wider = await repo.stockOverview(
      status: StockStatusFilter.low,
      lowStock: 12,
    );
    expect([for (final r in wider.data) r.productId], ['few', 'spread']);
    expect(api.queries.last['threshold'], 12);
  });

  test('with a branch picked, the server\'s answer stands', () async {
    final api = _FakeApi([_row('elsewhere', [66, 0])]);

    final out = await InventoryRepository(
      api,
    ).stockOverview(status: StockStatusFilter.out, locationId: 'l1');

    expect(out.data.single.productId, 'elsewhere');
    expect(api.queries.single['locationId'], 'l1');
  });

  test('a quantity range and a sort go by the number the row shows', () async {
    final api = _FakeApi([
      _row('a', [5, 20]),
      _row('b', [1, 1]),
      _row('c', [9, 0]),
      _row('d', [0, 7]),
    ]);
    final repo = InventoryRepository(api);
    const filter = StockListFilter(
      minQuantity: 2,
      maxQuantity: 10,
      sort: StockListSort.most,
    );

    final total = await repo.stockOverview(filter: filter);
    expect([for (final r in total.data) r.productId], ['c', 'd', 'b']);

    final branch = await repo.stockOverview(filter: filter, locationId: 'l0');
    expect([for (final r in branch.data) r.productId], ['c', 'a']);
  });

  test('one brand is the server\'s to answer, several are merged', () async {
    final api = _FakeApi([
      _row('a', [5]),
    ]);
    final repo = InventoryRepository(api);

    await repo.stockOverview(filter: const StockListFilter(brandIds: ['x']));
    expect(api.queries.single['brandId'], 'x');
    expect(api.queries.single['pageSize'], 50);

    api.queries.clear();
    final both = await repo.stockOverview(
      filter: const StockListFilter(brandIds: ['x', 'y'], categoryIds: ['k']),
    );
    expect([for (final q in api.queries) q['brandId']], ['x', 'y']);
    expect(api.queries.every((q) => q['categoryId'] == 'k'), isTrue);
    expect(both.total, 1);
  });

  test('a later page never comes from another filter\'s rows', () async {
    final api = _FakeApi([
      for (var i = 0; i < 60; i++) _row('p$i', [i]),
    ]);
    final repo = InventoryRepository(api);
    const wide = StockListFilter(minQuantity: 0);

    await repo.stockOverview(filter: wide);
    await repo.stockOverview(filter: const StockListFilter(maxQuantity: 3));

    final second = await repo.stockOverview(filter: wide, page: 2);
    expect(second.total, 60);
    expect(second.data, hasLength(10));
  });
}
