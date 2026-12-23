import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart'
    show meProvider;
import 'package:komero_mobile/src/features/inventory/product_stock_sheet.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/product.dart';
import 'package:komero_mobile/src/widgets/common.dart';

class _FakeLocations extends LocationRepository {
  _FakeLocations() : super(KomeroApi(SessionController()));

  @override
  Stream<List<ProductLocationStock>> forProductLive(String productId) =>
      Stream.value(const []);
}

class _FakeProducts extends ProductRepository {
  _FakeProducts() : super(KomeroApi(SessionController()));

  @override
  Future<Product> byId(String id) async => Product.fromJson({
    'id': id,
    'name': 'Chopper',
    'price': 1299.99,
    'discountPrice': 1099.99,
  });
}

void main() {
  testWidgets('opened without a price, reads both prices from the product', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => const Stream.empty()),
          locationRepositoryProvider.overrideWithValue(_FakeLocations()),
          productRepositoryProvider.overrideWithValue(_FakeProducts()),
        ],
        child: MaterialApp(
          theme: komeroLightTheme,
          locale: const Locale('ka'),
          supportedLocales: kSupportedLocales,
          localizationsDelegates: const [
            L.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showProductStockSheet(
                  context,
                  productId: 'p1',
                  productName: 'Chopper',
                  sku: '8430852115294',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    final shown = tester.widget<ProductPriceText>(
      find.byType(ProductPriceText),
    );
    expect(shown.price, 1299.99);
    expect(shown.discountPrice, 1099.99);
  });
}
