import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/branding.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/models/stats.dart';

final _me = Me(
  userId: 'u1',
  email: 'demo@komero.ge',
  username: 'demo',
  globalRole: 'Client',
  isPlatformAdmin: false,
  tenant: TenantMembership(tenantId: 't1', role: 'Owner', permissions: const []),
);

/// A fortnight of takings ending yesterday and today, so the hero has a
/// yesterday to compare itself against.
List<Map<String, Object>> _series() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  return [
    for (var back = 13; back >= 0; back--)
      {
        'date': today.subtract(Duration(days: back)).toIso8601String(),
        // Yesterday 400, today 520 — a +30% day.
        'revenue': back == 0 ? 520 : (back == 1 ? 400 : 300 + back * 11),
        'orderCount': 3,
      },
  ];
}

DashboardStats _dashboard() => DashboardStats.fromJson({
      'revenue': {
        'totalRevenue': 48200,
        'revenueToday': 520,
        'averageOrderValue': 86.4,
      },
      'orders': {
        'totalOrders': 612,
        'ordersToday': 6,
        'statusBreakdown': [
          {'status': 'pending', 'count': 4, 'percentage': 12.5},
          {'status': 'paid', 'count': 18, 'percentage': 56.2},
          {'status': 'shipped', 'count': 10, 'percentage': 31.3},
        ],
      },
      'salesOverTime': _series(),
      'topSellingProducts': [
        {
          'productId': 'p1',
          'productName': 'ზამთრის ქურთუკი',
          'totalUnitsSold': 24,
          'totalRevenue': 4320,
        },
        {
          'productId': 'p2',
          'productName': 'COURAGE GRAPHIC T-SHIRT',
          'totalUnitsSold': 11,
          'totalRevenue': 1595,
        },
      ],
      'inventory': {'lowStockCount': 7, 'outOfStockCount': 2},
    });

SummaryStats _summary() => SummaryStats.fromJson({
      'revenue': {'value': 18400, 'previousMonthValue': 16100, 'changePercentage': 14.3},
      'totalOrders': {'value': 212, 'previousMonthValue': 240, 'changePercentage': -11.7},
      'totalCustomers': {'value': 96, 'previousMonthValue': 80, 'changePercentage': 20},
      'totalProducts': {'value': 310, 'previousMonthValue': 300, 'changePercentage': 3.3},
    });

BehaviorOverview _behavior() => BehaviorOverview.fromJson({
      'sessions': 1840,
      'productViewSessions': 920,
      'cartSessions': 210,
      'cartViewSessions': 180,
      'checkoutSessions': 96,
      'purchaseSessions': 41,
      'activeNow': 12,
      'searches': 134,
      'wishlists': 22,
      'contactClicks': 9,
      'contactChannels': {'phone': 6, 'whatsapp': 3},
      'days': const [],
    });

Widget _home() => ProviderScope(
      overrides: [
        meProvider.overrideWith((ref) => Stream.value(_me)),
        storeBrandingProvider.overrideWith((ref) async => null),
        summaryProvider.overrideWith((ref) => Stream.value(_summary())),
        dashboardProvider.overrideWith((ref) => Stream.value(_dashboard())),
        behaviorProvider.overrideWith((ref) => Stream.value(_behavior())),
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
        home: const DashboardScreen(),
      ),
    );

void main() {
  testWidgets('home renders, and today is read against yesterday', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_home());
    // pump, not pumpAndSettle: the live pill breathes forever, so nothing on
    // this screen ever settles.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    // 520 against yesterday's 400 is +30%, and the caption says what it is
    // being compared with — a bare percentage beside a figure means nothing.
    expect(find.text('30%'), findsOneWidget);
    expect(find.text(L.of(tester.element(find.byType(DashboardScreen))).vsYesterday),
        findsOneWidget);

    // The whole page lays out at a phone width without an overflow.
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('no yesterday in the period means no comparison', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meProvider.overrideWith((ref) => Stream.value(_me)),
          storeBrandingProvider.overrideWith((ref) async => null),
          summaryProvider.overrideWith((ref) => Stream.value(_summary())),
          // A period that ended before yesterday: nothing to compare against.
          dashboardProvider.overrideWith((ref) => Stream.value(DashboardStats.fromJson({
              'revenue': {'revenueToday': 520},
              'orders': {'ordersToday': 6},
              'salesOverTime': [
                {'date': '2026-01-05T00:00:00Z', 'revenue': 400, 'orderCount': 2},
              ],
              'topSellingProducts': const [],
              'inventory': const {},
            }))),
          behaviorProvider.overrideWith((ref) => Stream.value(_behavior())),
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
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(
      find.text(L.of(tester.element(find.byType(DashboardScreen))).vsYesterday),
      findsNothing,
    );
  });
}
