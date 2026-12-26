import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/product.dart';
import 'package:komero_mobile/src/widgets/filter_sheet.dart';

/// 250 discounted products, `p0` 0% off up to `p249`, capped at 100 a page.
class _FakeApi extends KomeroApi {
  _FakeApi() : super(SessionController());

  final bodies = <Object?>[];

  static List<T> _slice<T>(List<T> all, Map<String, dynamic> query) {
    final asked = query['pageSize'] as int;
    final size = asked > 100 ? 100 : asked;

    return all.skip(((query['page'] as int) - 1) * size).take(size).toList();
  }

  @override
  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    bodies.add(body);

    return _slice([
          for (var i = 0; i < 250; i++)
            {
              'id': 'p$i',
              'name': 'p$i',
              'price': 100,
              'discountPrice': 100 - i % 50,
            },
        ], query!)
        as T;
  }

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async =>
      {
            'items': [
              for (final id in ['p10', 'p19', 'p20', 'p249', 'full-price'])
                {'productId': id, 'name': id, 'cells': const []},
            ],
            'total': 5,
            'page': 1,
            'pageSize': 200,
          }
          as T;
}

void main() {
  test('the percent is rounded, and a non-sale is 0', () {
    expect(discountPercent(9.99, 7.99), 20);
    expect(discountPercent(100, null), 0);
    expect(discountPercent(100, 0), 0);
    expect(discountPercent(100, 120), 0);
    expect(discountPercent(0, 0), 0);
  });

  test('products: every page is read, then paged by percent', () async {
    final api = _FakeApi();
    final repo = ProductRepository(api);
    final filter = ProductFilter(discount: DiscountRange.of(20, null));

    final pages = [
      for (var page = 1; page <= 4; page++)
        await repo.browse(filter: filter, page: page),
    ];

    // 30 of every 50 are 20% or more off.
    expect([for (final p in pages) p.length], [50, 50, 50, 0]);
    expect(
      pages
          .expand((p) => p)
          .every((p) => discountPercent(p.price, p.discountPrice) >= 20),
      isTrue,
    );
    expect(api.bodies.first, {'isDiscounted': true});
  });

  test('stock: only what the catalog says is that far off', () async {
    final page = await InventoryRepository(
      _FakeApi(),
    ).stockOverview(filter: StockListFilter(discount: DiscountRange.of(20, null)));

    expect([for (final r in page.data) r.productId], ['p20', 'p249']);
  });

  test('up to 20% leaves full price out, and both ends count', () {
    final upTo = DiscountRange.of(null, 20)!;
    expect([0, 1, 20, 21].map(upTo.holds), [false, true, true, false]);

    final between = DiscountRange.of(10, 20)!;
    expect([9, 10, 20, 21].map(between.holds), [false, true, true, false]);
    expect(DiscountRange.of(null, null), isNull);
  });

  testWidgets('either end is a tap or a typed number', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    DiscountRange? range;

    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        locale: const Locale('ka'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => Column(
              children: [
                DiscountFilterRow(
                  range: range,
                  isOpen: true,
                  onTap: () {},
                  onChanged: (next) => setState(() => range = next),
                ),
                TextButton(
                  onPressed: () => setState(() => range = null),
                  child: const Text('clear'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('<= 20%'));
    await tester.pumpAndSettle();
    expect((range?.min, range?.max), (null, 20));

    await tester.enterText(find.byType(TextField).first, '15');
    await tester.pumpAndSettle();
    expect((range?.min, range?.max), (15, 20));
    expect(find.text('15% - 20%'), findsOneWidget);

    await tester.tap(find.text('clear'));
    await tester.pumpAndSettle();
    expect(find.text('15'), findsNothing);
    expect(find.text('20'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
