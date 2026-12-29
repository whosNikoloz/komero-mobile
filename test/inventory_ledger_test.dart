import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/core/theme/tokens.dart';
import 'package:komero_mobile/src/features/inventory/branches_screen.dart';
import 'package:komero_mobile/src/features/inventory/count_detail_screen.dart';
import 'package:komero_mobile/src/features/inventory/location_chip.dart';
import 'package:komero_mobile/src/features/inventory/inventory_screen.dart'
    show locationsProvider, selectedLocationProvider;
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/order.dart' show Paged;

class _FakeLocations extends LocationRepository {
  _FakeLocations() : super(KomeroApi(SessionController()));

  @override
  Future<List<ProductLocationStock>> forProduct(String productId) async => [
        for (final (id, name, quantity) in [
          ('l1', '1610000200 - პეკინი', 10),
          ('l2', '1610000100 - გლდანი მოლი', 4),
          ('l3', '1610999900 - ორხევი, თენგიზ ჩანტლაძის I ჩიხი', 27),
          ('l4', 'ცარიელი', 0),
        ])
          ProductLocationStock.fromJson({
            'locationId': id,
            'locationName': name,
            'hasRow': true,
            'quantity': quantity,
          }),
      ];
}

/// The ledger, the transfer history and the count sheets all arrive as JSON
/// from `api/admin/stock-*`. These are the parses that would otherwise fail on
/// a shop floor with a phone in one hand.
void main() {
  test('a movement parses, and an unknown reason does not throw', () {
    final movement = StockMovement.fromJson({
      'id': 42,
      'at': '2026-12-01T09:30:00Z',
      'productId': 'p1',
      'productName': 'COURAGE GRAPHIC T-SHIRT',
      'locationId': 'l1',
      'locationName': 'ვაკის მაღაზია',
      'quantityDelta': -2,
      'reservedDelta': 0,
      'quantityAfter': 92,
      'reservedAfter': 0,
      'availableAfter': 92,
      'reason': 'pos_sale',
      'referenceLabel': '#1042',
    });

    expect(movement.quantityDelta, -2);
    expect(movement.reason, StockMovementReason.posSale);
    expect(movement.at, isNotNull);

    // A reason this build has never heard of must still render as a row.
    expect(
      StockMovementReason.fromWire('teleportation'),
      StockMovementReason.other,
    );
  });

  test('a paged admin list reads `items`, not just `data`', () {
    final page = Paged.fromJson({
      'items': [
        {
          'id': 1,
          'productId': 'p1',
          'locationId': 'l1',
          'quantityDelta': 1,
          'reservedDelta': 0,
          'quantityAfter': 1,
          'availableAfter': 1,
          'reason': 'admin_set',
        },
      ],
      'total': 120,
      'page': 2,
      'pageSize': 50,
    }, StockMovement.fromJson);

    expect(page.data, hasLength(1));
    expect(page.total, 120);
    // 2 * 50 < 120: there is a third page.
    expect(page.hasMore, isTrue);
  });

  test('a transfer line keeps an empty field apart from a zero', () {
    final view = TransferOrderView.fromJson({
      'transfer': {
        'id': 't1',
        'status': 'collected',
        'fromLocationId': 'l1',
        'toLocationId': 'l2',
        'createdBy': 'user@store.ge (f23eac2e-1)',
      },
      'locations': [
        {'id': 'l3', 'name': 'C', 'isActive': true},
        {'id': 'l2', 'name': 'B', 'isActive': true},
        {'id': 'l4', 'name': 'D', 'isActive': false},
        {'id': 'l1', 'name': 'A', 'isActive': true},
      ],
      'lines': [
        {'productId': 'p1', 'ordered': 5, 'sent': 0, 'arrived': null},
      ],
    });

    expect(view.lines.single.sent, 0);
    expect(view.lines.single.arrived, isNull);
    expect(view.lines.single.difference, isNull);
    expect(view.transfer.createdBy, 'user@store.ge');
    expect(view.transfer.stepLocationId, 'l2');
    expect(view.places.map((p) => p.id), ['l1', 'l2', 'l3']);
    expect(TransferStatus.fromWire('cancelled').isOpen, isFalse);
  });

  test('an uncounted line stays null, and a counted one keeps its difference', () {
    final view = StockCountView.fromJson({
      'count': {
        'id': 'c1',
        'locationId': 'l1',
        'locationName': 'ვაკის მაღაზია',
        'status': 'draft',
        'createdAt': '2026-12-10T08:00:00Z',
        'lines': 2,
        'counted': 1,
        'differences': 1,
      },
      'lines': [
        {
          'productId': 'p1',
          'name': 'ჯინსი',
          'expected': 10,
          'current': 10,
          'reserved': 0,
          'counted': 8,
          'difference': -2,
          'moved': false,
        },
        {
          'productId': 'p2',
          'name': 'მაისური',
          'expected': 4,
          'current': 4,
          'reserved': 1,
          'moved': true,
        },
      ],
    });

    expect(view.count.isDraft, isTrue);
    expect(view.lines.first.counted, 8);
    expect(view.lines.first.isCounted, isTrue);
    expect(view.lines.last.counted, isNull);
    expect(view.lines.last.moved, isTrue);
  });

  test('a saved line sends an absolute count, or clears it', () {
    expect(
      StockCountLineInput(productId: 'p1', counted: 14).toJson(),
      {'productId': 'p1', 'counted': 14},
    );
    expect(
      StockCountLineInput(productId: 'p1', clear: true).toJson(),
      {'productId': 'p1', 'clear': true},
    );
  });

  testWidgets('a count sheet renders its lines and the difference', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final view = StockCountView(
      count: StockCountSummary(
        id: 'c1',
        locationId: 'l1',
        locationName: 'ვაკის მაღაზია',
        status: StockCountStatus.draft,
        createdAt: DateTime(2026, 12, 10, 8),
        lines: 1,
        counted: 1,
        differences: 1,
      ),
      lines: [
        StockCountLine(
          productId: 'p1',
          name: 'COURAGE GRAPHIC T-SHIRT',
          expected: 10,
          current: 10,
          reserved: 0,
          counted: 8,
          difference: -2,
          moved: false,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationRepositoryProvider.overrideWithValue(_FakeLocations()),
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
          home: CountDetailScreen(countId: 'c1', initial: view),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    // The count, and the gap against what the branch holds.
    expect(find.text('8'), findsWidgets);
    expect(find.text('-2'), findsWidgets);
    // Every other branch, most first, without its ERP code or address;
    // an empty one says 0, and the one being counted is left out.
    final others = find.text('27 ორხევი  ·  4 გლდანი მოლი  ·  0 ცარიელი');
    expect(others, findsOneWidget);
    // Plain, amber (5 or fewer) and red, as in the balances list.
    final colours = tester.element(others).c;
    final spans = (tester.widget<Text>(others).textSpan! as TextSpan).children!;
    Color? colourOf(String text) => spans
        .firstWhere((s) => (s as TextSpan).text == text)
        .style
        ?.color;
    expect(colourOf('ორხევი'), isNull);
    expect(colourOf('გლდანი მოლი'), colours.warning);
    expect(colourOf('ცარიელი'), colours.error);
    expect(find.byIcon(LucideIcons.camera), findsOneWidget);

    // Search, then the clear button brings the line back.
    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('COURAGE GRAPHIC T-SHIRT'), findsNothing);
    await tester.tap(find.byIcon(LucideIcons.circle_x));
    await tester.pumpAndSettle();
    expect(find.text('COURAGE GRAPHIC T-SHIRT'), findsOneWidget);
  });

  testWidgets('the branch list fits a phone with Georgian names', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationsProvider.overrideWith(
            (ref) => Stream.value([
              StockLocation(
                id: 'l1',
                name: 'მთავარი საწყობი',
                kind: StockLocationKind.warehouse,
                isWebSource: true,
                isActive: true,
                productCount: 412,
                totalQuantity: 10483,
                totalReserved: 24,
              ),
              StockLocation(
                id: 'l2',
                name: 'ვაკის ფილიალი, ჭავჭავაძის გამზირი 37',
                kind: StockLocationKind.store,
                isWebSource: false,
                isActive: false,
                productCount: 96,
                totalQuantity: 310,
                totalReserved: 0,
              ),
            ]),
          ),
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
          home: const BranchesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.text('10483'), findsOneWidget);
  });

  testWidgets('picking every branch clears the filter', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final l = lookupL(const Locale('ka'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationsProvider.overrideWith(
            (ref) => Stream.value([
              StockLocation(
                id: 'l1',
                name: 'Main warehouse',
                kind: StockLocationKind.warehouse,
                isWebSource: true,
                isActive: true,
                productCount: 1,
                totalQuantity: 1,
                totalReserved: 0,
              ),
              StockLocation(
                id: 'l2',
                name: 'გლდანი მოლი',
                kind: StockLocationKind.store,
                isWebSource: false,
                isActive: true,
                productCount: 1,
                totalQuantity: 1,
                totalReserved: 0,
              ),
            ]),
          ),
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
            body: Consumer(
              builder: (context, ref, _) => Column(
                children: [
                  const LocationChip(),
                  Text('picked=${ref.watch(selectedLocationProvider) ?? '-'}'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pick a branch...
    await tester.tap(find.byType(LocationChip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('გლდანი მოლი').last);
    await tester.pumpAndSettle();

    expect(find.text('picked=l2'), findsOneWidget);

    // ...and back to all of them. This row carried a null value, which
    // PopupMenuButton reports as a dismissed menu — so it used to do nothing.
    await tester.tap(find.byType(LocationChip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.allLocations).last);
    await tester.pumpAndSettle();

    expect(find.text('picked=-'), findsOneWidget);
  });

  test('a branch name drops its ERP code, and only that', () {
    expect(branchName('1610000200 - პეკინი'), 'პეკინი');
    expect(branchName('1610000200 – პეკინი'), 'პეკინი');
    expect(branchName('პეკინი 7'), 'პეკინი 7');
    expect(branchName('1610000200 - '), '1610000200 - ');

    const raw = '1610000200 - პეკინი';
    expect(StockLocation.fromJson({'name': raw}).name, 'პეკინი');
    expect(
      ProductLocationStock.fromJson({'locationName': raw}).locationName,
      'პეკინი',
    );
    final move = TransferOrder.fromJson({
      'fromLocationName': raw,
      'toLocationName': null,
    });
    expect(move.fromLocationName, 'პეკინი');
    expect(move.toLocationName, isNull);
  });
}
