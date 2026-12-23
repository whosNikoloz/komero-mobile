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
  });

  test('with a branch picked, the server\'s answer stands', () async {
    final api = _FakeApi([_row('elsewhere', [66, 0])]);

    final out = await InventoryRepository(
      api,
    ).stockOverview(status: StockStatusFilter.out, locationId: 'l1');

    expect(out.data.single.productId, 'elsewhere');
    expect(api.queries.single['locationId'], 'l1');
  });
}
