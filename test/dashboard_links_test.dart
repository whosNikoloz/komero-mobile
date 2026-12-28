import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/branding.dart';
import 'package:komero_mobile/src/data/order_stream.dart';
import 'package:komero_mobile/src/l10n_ext.dart';
import 'package:komero_mobile/src/features/customers/customers_screen.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart';
import 'package:komero_mobile/src/features/inventory/inventory_screen.dart'
    show StockFilter, stockFilterProvider;
import 'package:komero_mobile/src/features/orders/order_filter.dart';
import 'package:komero_mobile/src/features/shell/app_shell.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/models/order.dart';
import 'package:komero_mobile/src/models/stats.dart';

OrderFilter? _seen;
StockFilter? _seenStock;

/// Home, and an Orders tab that is first built when it is opened — as in the
/// shell, so a filter lost between the two shows up here.
class _Tabs extends ConsumerWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) => IndexedStack(
    index: ref.watch(navIndexProvider),
    children: [
      const DashboardScreen(),
      if (ref.watch(navIndexProvider) == 1)
        Consumer(
          builder: (_, ref, _) {
            _seen = ref.watch(orderFilterProvider);
            return const SizedBox();
          },
        )
      else
        const SizedBox(),
      if (ref.watch(navIndexProvider) == 2)
        Consumer(
          builder: (_, ref, _) {
            _seenStock = ref.watch(stockFilterProvider);
            return const SizedBox();
          },
        )
      else
        const SizedBox(),
    ],
  );
}

Future<L> _pump(WidgetTester tester, {required String role}) async {
  _seen = null;
  // Tall enough that the whole page is on screen.
  tester.view.physicalSize = const Size(1080, 7500);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        meProvider.overrideWith(
          (ref) => Stream.value(
            Me(
              userId: 'u1',
              email: 'demo@komero.ge',
              username: 'demo',
              globalRole: 'Client',
              isPlatformAdmin: false,
              tenant: TenantMembership(
                tenantId: 't1',
                role: role,
                permissions: const ['analytics.view'],
              ),
            ),
          ),
        ),
        orderEventsProvider.overrideWith((ref) => const Stream.empty()),
        storeBrandingProvider.overrideWith((ref) async => null),
        customersProvider.overrideWith((ref) => Completer<Never>().future),
        behaviorProvider.overrideWith((ref) => const Stream.empty()),
        summaryProvider.overrideWith(
          (ref) => Stream.value(SummaryStats.fromJson(const {})),
        ),
        dashboardProvider.overrideWith(
          (ref) => Stream.value(
            DashboardStats.fromJson({
              'inventory': {'outOfStockCount': 5},
              'orders': {
                'statusBreakdown': [
                  {'status': 'Paid', 'count': 2, 'percentage': 66},
                  {'status': 'Cancelled', 'count': 1, 'percentage': 33},
                ],
              },
            }),
          ),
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
        home: const _Tabs(),
      ),
    ),
  );
  await _frames(tester);

  return L.of(tester.element(find.byType(DashboardScreen)));
}

// Not pumpAndSettle: the live pill never settles.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('a status opens the orders in it', (tester) async {
    final l = await _pump(tester, role: 'Owner');

    await tester.tap(find.text(l.orderStatusLabel(OrderStatus.cancelled)));
    await _frames(tester);

    expect(_seen?.statuses, {OrderStatus.cancelled});
  });

  testWidgets('orders to fulfil opens the unshipped ones', (tester) async {
    final l = await _pump(tester, role: 'Owner');

    await tester.tap(find.text(l.ordersToFulfil));
    await _frames(tester);

    expect(_seen?.statuses, {
      OrderStatus.pending,
      OrderStatus.paid,
      OrderStatus.processing,
    });
  });

  testWidgets('out of stock opens what ran out', (tester) async {
    final l = await _pump(tester, role: 'Owner');

    await tester.tap(find.text(l.outOfStock));
    await _frames(tester);

    expect(_seenStock, StockFilter.out);
  });

  testWidgets('the 30-day orders open those 30 days', (tester) async {
    final l = await _pump(tester, role: 'Owner');

    // Today, the picked period, then the last 30 days.
    await tester.tap(find.text(l.orders).last);
    await _frames(tester);

    expect(_seen?.dateRange, OrderDateRange.last30Days);
  });

  testWidgets('customers open the customer list', (tester) async {
    final l = await _pump(tester, role: 'Owner');

    await tester.tap(find.text(l.customers));
    await tester.pump();

    expect(find.byType(CustomersScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('no permission, no way in', (tester) async {
    final l = await _pump(tester, role: 'Staff');

    await tester.tap(find.text(l.orders).last, warnIfMissed: false);
    await _frames(tester);

    expect(_seen, isNull);
  });
}
