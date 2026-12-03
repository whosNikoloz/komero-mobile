import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/orders/order_filter.dart';
import 'package:komero_mobile/src/features/orders/orders_screen.dart';
import 'package:komero_mobile/src/models/order.dart';

/// Pages of orders where only the last one holds a `delivered` order: with a
/// status filter on, the screen has to keep asking for pages until it finds
/// the rows the operator filtered for.
class _PagedOrders implements OrderRepository {
  int pagesFetched = 0;

  static const _pageSize = 20;
  static const _pages = 3;

  @override
  Future<Paged<OrderSummary>> list({
    int page = 1,
    int pageSize = _pageSize,
    OrderChannel? channel,
  }) async {
    pagesFetched = page;

    return Paged(
      page: page,
      pageSize: _pageSize,
      total: _pageSize * _pages,
      data: [
        for (var i = 0; i < _pageSize; i++)
          OrderSummary(
            id: 'p$page-$i',
            date: DateTime(2026, 1, 1),
            // Only the final page carries the status being filtered for.
            status: page == _pages && i == 0
                ? OrderStatus.delivered
                : OrderStatus.pending,
            items: 1,
            total: 10,
            customerName: 'Order $page-$i',
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a filter that matches nothing yet keeps paging', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final repo = _PagedOrders();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderRepositoryProvider.overrideWithValue(repo),
          orderFilterProvider.overrideWith(
            (ref) => OrderFilter(statuses: {OrderStatus.delivered}),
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
          home: const OrdersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    // Pages 1 and 2 hold nothing the filter wants; before the footer drove the
    // paging the screen stopped at page 1 and claimed there was nothing.
    expect(repo.pagesFetched, 3);
    expect(find.textContaining('Order 3-0'), findsOneWidget);
  });
}
