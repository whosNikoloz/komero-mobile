import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/branding.dart';
import 'package:komero_mobile/src/data/admin_repositories.dart';
import 'package:komero_mobile/src/features/customers/customers_screen.dart';
import 'package:komero_mobile/src/features/settings/delivery_screen.dart';
import 'package:komero_mobile/src/features/settings/integrations_screen.dart';
import 'package:komero_mobile/src/features/settings/staff_screen.dart';
import 'package:komero_mobile/src/features/orders/order_detail_screen.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart'
    show meProvider;
import 'package:komero_mobile/src/features/dashboard/behavior_screen.dart';
import 'package:komero_mobile/src/features/auth/login_screen.dart';
import 'package:komero_mobile/src/features/auth/welcome_screen.dart';
import 'package:komero_mobile/src/features/inventory/inventory_screen.dart';
import 'package:komero_mobile/src/features/products/products_screen.dart';
import 'package:komero_mobile/src/features/settings/settings_screen.dart';
import 'package:komero_mobile/src/features/support/support_screen.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/models/order.dart';
import 'package:komero_mobile/src/models/product.dart';
import 'package:komero_mobile/src/models/stats.dart';
import 'package:komero_mobile/src/widgets/common.dart';

/// The balances list reads one paged endpoint; this answers it without a
/// network. The api instance is never used — no request leaves a fake.
class _FakeInventory extends InventoryRepository {
  _FakeInventory(this.rows) : super(KomeroApi(SessionController()));

  final List<StockOverviewRow> rows;

  @override
  Future<Paged<StockOverviewRow>> stockOverview({
    String? search,
    String? locationId,
    StockStatusFilter status = StockStatusFilter.all,
    StockListFilter filter = const StockListFilter(),
    int lowStock = kDefaultLowStock,
    int page = 1,
    int pageSize = 50,
  }) async =>
      Paged(page: 1, pageSize: pageSize, total: rows.length, data: rows);
}

class _FakePrices extends ProductRepository {
  _FakePrices() : super(KomeroApi(SessionController()));

  @override
  Future<List<Product>> byIds(List<String> ids) async => [
        Product.fromJson({'id': ids.first, 'price': 1299.99, 'discountPrice': 1099.99}),
      ];
}

/// Pumps real screens with canned data. Catches the layout faults that only
/// appear once a screen actually renders — the kind `flutter analyze` cannot
/// see and that otherwise surface as a wall of RenderBox assertions on device.
/// The app chrome a screen needs to render: theme, Georgian locale, l10n.
/// Callers wrap it in their own ProviderScope so the override list keeps its
/// inferred type (`Override` is not exported from flutter_riverpod).
Widget _app(Widget child) {
  return MaterialApp(
      theme: komeroLightTheme,
      locale: const Locale('ka'),
      supportedLocales: kSupportedLocales,
      localizationsDelegates: const [
        L.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
  );
}

OrderDetail _order({double? lat, double? lng}) => OrderDetail(
      id: '019fccc4-4233-7766-9c7f-deb282b3beba',
      date: DateTime(2026, 10, 1, 14, 30),
      status: OrderStatus.paid,
      items: 2,
      total: 255,
      subtotal: 245,
      tax: 0,
      shippingCost: 10,
      discount: 0,
      channel: OrderChannel.webShop,
      customerName: 'ნიკოლოზ ქობაიძე',
      orderNumber: '1042',
      currency: 'GEL',
      shippingAddress: 'თბილისი, ჭავჭავაძის გამზირი 37',
      shippingLatitude: lat,
      shippingLongitude: lng,
      orderItems: [
        OrderItem(id: '1', name: 'COURAGE GRAPHIC T-SHIRT', price: 145, quantity: 1, sku: 'PAR-PRA-001'),
        OrderItem(id: '2', name: 'FADED SKINNY JEANS', price: 100, quantity: 1, sku: 'FOR-GUC-002'),
      ],
      customer: OrderCustomer(
        firstName: 'ნიკოლოზ',
        lastName: 'ქობაიძე',
        email: 'demo@komero.ge',
        phoneNumber: '+995555123456',
      ),
    );

final _me = Me(
  userId: 'u1',
  email: 'demo@komero.ge',
  username: 'demo',
  globalRole: 'Client',
  isPlatformAdmin: false,
  tenant: TenantMembership(tenantId: 't1', role: 'Owner', permissions: const []),
);

void main() {
  // A phone, not the 800x600 test default — overflows show up at real widths.
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('order detail renders with a map pin', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          storeBrandingProvider.overrideWith((ref) async => null),
          orderDetailProvider('x').overrideWith(
            (ref) async => _order(lat: 41.7151, lng: 44.7717),
          ),
        ],
        child: _app(const OrderDetailScreen(orderId: 'x')),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.textContaining('1042'), findsWidgets);
  });

  testWidgets('order detail renders without a map pin', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          storeBrandingProvider.overrideWith((ref) async => null),
          orderDetailProvider('y').overrideWith((ref) async => _order()),
        ],
        child: _app(const OrderDetailScreen(orderId: 'y')),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('products list renders', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          productListProvider.overrideWith(() => _FakeProducts([
                Product(
                  id: 'p1',
                  name: 'COURAGE GRAPHIC T-SHIRT',
                  price: 145,
                  discountPrice: 99,
                  status: StockStatus.inStock,
                  condition: ProductCondition.isNew,
                  sku: 'PAR-PRA-001',
                  stockQuantity: 94,
                ),
                Product(
                  id: 'p2',
                  name: 'ძალიან გრძელი ქართული პროდუქტის სახელი რომელიც ორ ხაზზე გადადის',
                  price: 210,
                  status: StockStatus.outOfStock,
                  condition: ProductCondition.isNew,
                ),
              ])),
        ],
        child: _app(const ProductsScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('the select button ticks products without a long press', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          stockPhotoCoversProvider.overrideWith((ref) async => const {}),
          productListProvider.overrideWith(() => _FakeProducts([
                for (final id in ['p1', 'p2'])
                  Product(
                    id: id,
                    name: 'Product $id',
                    price: 1,
                    status: StockStatus.inStock,
                    condition: ProductCondition.isNew,
                  ),
              ])),
        ],
        child: _app(const ProductsScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    Future<void> tap(Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    final select = find.byTooltip('პროდუქტების მონიშვნა');

    await tap(select);
    expect(select, findsNothing);
    // Ticked and unticked: still selecting, until it is closed.
    await tap(find.text('Product p1'));
    await tap(find.text('Product p1'));
    expect(select, findsNothing);
    await tap(find.byTooltip('დახურვა'));
    expect(select, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('products list chrome renders with no rows', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          productListProvider.overrideWith(() => _FakeProducts(const [])),
        ],
        child: _app(const ProductsScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('inventory list renders with pictures and SKUs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productRepositoryProvider.overrideWithValue(_FakePrices()),
          meProvider.overrideWith((ref) => Stream.value(_me)),
          locationsProvider.overrideWith(
            (ref) => Stream.value([
              StockLocation(
                id: 'l1',
                name: 'Main warehouse',
                kind: StockLocationKind.warehouse,
                isWebSource: true,
                isActive: true,
                productCount: 2,
                totalQuantity: 10,
                totalReserved: 0,
              ),
            ]),
          ),
          inventoryRepositoryProvider.overrideWithValue(
            _FakeInventory([
              StockOverviewRow(
                productId: 'p1',
                name: 'KERSTEN შანდალი - მასალა: ბრონზა, ფერი: ოქროსფერი',
                sku: 'KER-001',
                image: null,
                isActive: true,
                cells: [
                  StockOverviewCell(
                    locationId: 'l1',
                    hasRow: true,
                    quantity: 8,
                    reserved: 0,
                    available: 8,
                  ),
                ],
              ),
              StockOverviewRow(
                productId: 'p2',
                name: 'ამოწურული პროდუქტი',
                isActive: true,
                cells: [
                  StockOverviewCell(
                    locationId: 'l1',
                    hasRow: true,
                    quantity: 0,
                    reserved: 0,
                    available: 0,
                  ),
                ],
              ),
            ]),
          ),
        ],
        child: _app(const InventoryScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    // Every row has a picture slot and its SKU. Branch names are deliberately
    // not on the line — they only ever truncated.
    expect(find.byType(EntityThumb), findsNWidgets(2));
    expect(find.textContaining('KER-001'), findsOneWidget);
    expect(find.textContaining('Main warehouse'), findsNothing);
    // The one product the price read answered for; the other row stays blank.
    final price = tester.widget<ProductPriceText>(find.byType(ProductPriceText));
    expect(price.price, 1299.99);
    expect(price.discountPrice, 1099.99);

    // The filter sheet: pick a range, and the list says it is filtered.
    await tester.tap(find.byIcon(LucideIcons.sliders_horizontal));
    await tester.pumpAndSettle();
    await tester.tap(find.text('რაოდენობა').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1-10'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('1 ფილტრი'), findsOneWidget);

    // The low line is changed in the same sheet, is no filter, and is kept.
    await tester.tap(find.byIcon(LucideIcons.sliders_horizontal));
    await tester.pumpAndSettle();
    await tester.tap(find.text('<= 5'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '5'), '12');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('1 ფილტრი'), findsOneWidget);
    expect(await PrefsController.storedLowStock(), 12);
  });

  testWidgets('settings renders', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          storeBrandingProvider.overrideWith(
            (ref) async => const StoreBranding(name: 'Shoper'),
          ),
        ],
        child: _app(const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    // Theme and language change in one tap, with no sheet in between.
    SharedPreferences.setMockInitialValues({});
    final prefs = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    await tester.scrollUntilVisible(find.byTooltip('Русский'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.moon));
    await tester.tap(find.byTooltip('Русский'));
    await tester.pumpAndSettle();
    expect(prefs.read(prefsProvider).themeMode, ThemeMode.dark);
    expect(prefs.read(prefsProvider).localeCode, 'ru');
    expect(tester.takeException(), isNull);
  });

  testWidgets('login renders', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(child: _app(const LoginScreen())),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  // The welcome carousel is a fixed-height mock, so it is exactly the kind of
  // layout a large system font breaks — which is how it first overflowed.
  // pumpAndSettle is out: the marquee ticker never stops.
  for (final scale in [1.0, 1.6, 2.4]) {
    testWidgets('welcome renders at text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: _app(const WelcomeScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('customer behaviour renders every tab', (tester) async {
    final overview = BehaviorOverview.fromJson({
      'sessions': 420,
      'productViewSessions': 260,
      'cartSessions': 80,
      'checkoutSessions': 35,
      'purchaseSessions': 18,
      'activeNow': 3,
      'searches': 64,
      'wishlists': 12,
      'contactClicks': 9,
      'contactChannels': {'phone': 6, 'whatsapp': 3},
      'days': [
        for (var d = 1; d <= 10; d++)
          {'day': '2026-10-0$d', 'sessions': 40 + d, 'purchaseSessions': d},
      ],
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          behaviorOverviewProvider.overrideWith((ref) async => overview),
          sourcesProvider.overrideWith(
            (ref) async => [
              SourceRow.fromJson({
                'source': 'facebook',
                'sessions': 200,
                'purchaseSessions': 10,
              }),
            ],
          ),
          searchTermsProvider.overrideWith(
            (ref) async => [
              SearchTerm.fromJson({
                'term': 'ჩექმები',
                'searches': 14,
                'zeroResultSearches': 5,
              }),
            ],
          ),
          productBehaviorProvider.overrideWith(
            (ref) async => [
              ProductBehavior.fromJson({
                'productId': 'p1',
                'name': 'ზამთრის ქურთუკი',
                'views': 120,
                'cartAdds': 9,
                'unitsSold': 3,
                'cartRate': 7.5,
              }),
            ],
          ),
          aiUsageProvider.overrideWith(
            (ref) async => AiUsageReport.fromJson({
              'sessions': 420,
              'aiSessions': 90,
              'aiCartSessions': 20,
              'aiPurchaseSessions': 7,
              'otherSessions': 330,
              'otherPurchaseSessions': 11,
              'features': [
                {
                  'feature': 'chat',
                  'uses': 60,
                  'sessions': 40,
                  'failures': 2,
                  'orderSessions': 4,
                },
                {'feature': 'recommendations', 'uses': 30, 'sessions': 25},
              ],
              'questions': [
                {
                  'text': 'აქვს გარანტია?',
                  'times': 5,
                  'answeredWithProducts': 2,
                },
              ],
              'searches': [
                {'term': 'კარავი', 'searches': 4, 'zeroAiHits': 4},
              ],
              'cartRecovery': {
                'shown': 12,
                'continued': 5,
                'orderSessions': 2,
              },
            }),
          ),
          abandonedProvider.overrideWith(
            (ref) async => Paged.fromJson({
              'total': 1,
              'data': [
                {
                  'sessionId': 's1',
                  'lastActivityAt': '2026-10-10T12:00:00Z',
                  'stepReached': 'payment',
                  'value': 180,
                  'items': [
                    {'productId': 'p1', 'quantity': 1, 'price': 180},
                  ],
                },
              ],
            }, AbandonedSession.fromJson),
          ),
        ],
        child: _app(const BehaviorScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    // Each tab lays out on its own — an overflow only shows once it is built.
    for (final tab in [1, 2, 3]) {
      await tester.tap(find.byType(Tab).at(tab));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
  });


  testWidgets('customers list renders', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          customersProvider.overrideWith(
            (ref) async => (
              items: [
                Customer.fromJson({
                  'id': 'c1',
                  'firstName': 'ნიკოლოზ',
                  'lastName': 'ქობაიძე',
                  'email': 'demo@komero.ge',
                  'phone': '+995555123456',
                  'ordersCount': 4,
                  'totalSpent': 1820.5,
                }),
                Customer.fromJson({
                  'id': 'c2',
                  'email': 'guest-with-a-very-long-address@example.com',
                  'ordersCount': 1,
                  'totalSpent': 99,
                }),
              ],
              total: 2,
              hasMore: false,
            ),
          ),
        ],
        child: _app(const CustomersScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('staff list renders for an owner', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          permissionTemplatesProvider.overrideWith(
            (ref) async => [(id: 't1', name: 'Seller')],
          ),
          operatorsProvider.overrideWith(
            (ref) async => [
              Operator.fromJson({
                'userId': 'u1',
                'email': 'owner@komero.ge',
                'role': 'Owner',
              }),
              Operator.fromJson({
                'userId': 'u2',
                'email': 'staff@komero.ge',
                'username': 'ოპერატორი',
                'role': 'Member',
                'isActive': false,
                'permissionTemplateId': 't1',
                'permissionTemplateName': 'Seller',
              }),
            ],
          ),
        ],
        child: _app(const StaffScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('delivery zones render with their rates', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          shippingZonesProvider.overrideWith(
            (ref) async => [
              ShippingZone.fromJson({
                'id': 'z1',
                'name': 'თბილისი',
                'cities': 'თბილისი, რუსთავი',
                'isActive': true,
                'rules': [
                  {
                    'id': 'r1',
                    'shippingZoneId': 'z1',
                    'name': 'სტანდარტული',
                    'calculationMethod': 0,
                    'baseRate': 5,
                    'currency': 'GEL',
                    'freeShippingThreshold': 100,
                    'estimatedDeliveryDays': 2,
                    'isActive': true,
                  },
                ],
              }),
              ShippingZone.fromJson({
                'id': 'z2',
                'name': 'რეგიონები',
                'cities': 'ყველა სხვა ქალაქი',
                'isActive': false,
                'rules': [],
              }),
            ],
          ),
        ],
        child: _app(const DeliveryScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('integrations render grouped by category', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          integrationsProvider.overrideWith(
            (ref) async => [
              IntegrationStatus.fromJson({
                'integrationType': 3,
                'integrationTypeName': 'BOG',
                'category': 'Payment',
                'isEnabled': true,
                'isPrimary': true,
              }),
              IntegrationStatus.fromJson({
                'integrationType': 7,
                'integrationTypeName': 'Quickshipper',
                'category': 'Delivery',
                'isEnabled': false,
              }),
            ],
          ),
        ],
        child: _app(const IntegrationsScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('support assistant answers a topic and offers the channels',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: _app(
          // Stills the typing dots: a repeating animation means
          // pumpAndSettle never returns.
          const MediaQuery(
            data: MediaQueryData(
              size: Size(360, 780),
              disableAnimations: true,
            ),
            child: SupportScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l = lookupL(const Locale('ka'));

    // The quick replies are the only Wrap on the screen, which is how a
    // chip is told apart from the same words echoed in a bubble above.
    Finder chip(String label) =>
        find.descendant(of: find.byType(Wrap), matching: find.text(label));

    expect(find.text(l.supportGreeting), findsOneWidget);
    expect(chip(l.supportTopicOrders), findsOneWidget);

    await tester.tap(chip(l.supportTopicOrders));
    await tester.pumpAndSettle();

    // The answer, and the ways through to a person under it.
    expect(find.text(l.supportAnswerOrders), findsOneWidget);
    expect(find.text(l.supportEmail), findsOneWidget);
    expect(find.text(l.supportCall), findsOneWidget);

    // An answered topic drops out of the quick replies; the handoff never does.
    expect(chip(l.supportTopicOrders), findsNothing);
    expect(chip(l.supportTopicHuman), findsOneWidget);
  });
}

/// The products screen pages through its notifier, so a fixture has to be a
/// notifier as well — a fixed first page with nothing after it.
class _FakeProducts extends ProductsController {
  _FakeProducts(this.items);

  final List<Product> items;

  @override
  Future<List<Product>> build() async => items;
}
