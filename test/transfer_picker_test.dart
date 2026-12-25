import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/inventory/inventory_screen.dart'
    show locationsProvider, transferDestinationsProvider;
import 'package:komero_mobile/src/features/inventory/transfer_screen.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/product.dart';

class _Catalog extends ProductRepository {
  _Catalog() : super(KomeroApi(SessionController()));

  final asked = <(String, int)>[];

  @override
  Future<List<Product>> browse({
    String query = '',
    ProductFilter filter = const ProductFilter(),
    int page = 1,
  }) async {
    asked.add((query, page));

    final count = query.isNotEmpty ? 1 : (page == 1 ? 50 : 3);

    return [
      for (var i = 0; i < count; i++)
        Product.fromJson({'id': '$query$page-$i', 'name': 'P$query $page-$i'}),
    ];
  }
}

void main() {
  testWidgets('the picker opens on the catalog, pages, and searches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final catalog = _Catalog();
    final branches = [
      for (final id in ['a', 'b'])
        StockLocation.fromJson({'id': id, 'name': id, 'isActive': true}),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productRepositoryProvider.overrideWithValue(catalog),
          locationsProvider.overrideWith((ref) => Stream.value(branches)),
          transferDestinationsProvider.overrideWith((ref) async => branches),
        ],
        child: MaterialApp(
          theme: komeroLightTheme,
          locale: const Locale('ka'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          home: const TransferScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('პროდუქტის დამატება'));
    await tester.pumpAndSettle();

    expect(find.text('P 1-0'), findsOneWidget);
    expect(catalog.asked, [('', 1)]);

    await tester.scrollUntilVisible(
      find.text('P 2-2'),
      600,
      scrollable: find
          .ancestor(
            of: find.byType(ListTile).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(catalog.asked, [('', 1), ('', 2)]);

    await tester.enterText(find.byType(TextField).last, 'bear');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(catalog.asked.last, ('bear', 1));

    await tester.tap(find.text('Pbear 1-0'));
    await tester.pumpAndSettle();
    expect(find.text('Pbear 1-0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
