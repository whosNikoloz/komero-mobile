import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/features/dashboard/sales_export.dart';
import 'package:komero_mobile/src/models/stats.dart';

/// The export is one join and one escape rule. The escape rule is the part
/// that silently corrupts a bookkeeper's spreadsheet when it is wrong, so it
/// is the part with a test.
void main() {
  late BuildContext ctx;

  Future<void> pumpContext(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ka'),
        supportedLocales: kSupportedLocales,
        localizationsDelegates: const [
          L.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            ctx = context;

            return const SizedBox();
          },
        ),
      ),
    );
  }

  DashboardStats stats() => DashboardStats.fromJson({
    'revenue': {'revenueToday': 100, 'totalRevenue': 1069},
    'orders': {'ordersToday': 2, 'totalOrders': 12},
    'salesOverTime': [
      {'date': '2026-11-28T00:00:00Z', 'revenue': 520.5, 'orderCount': 6},
      {'date': '2026-11-29T00:00:00Z', 'revenue': 0, 'orderCount': 0},
    ],
    'topSellingProducts': const [],
    'inventory': const {},
  });

  testWidgets('one row per day, then the period total', (tester) async {
    await pumpContext(tester);

    final csv = buildSalesCsv(context: ctx, stats: stats());
    final lines = csv.split('\r\n');

    expect(lines.length, 5, reason: 'header, two days, a gap, the total');
    expect(lines[1], startsWith('2026-11-28,520.5,6'));
    // A day with no sales is a row of zeroes, not a missing row — a gap in
    // the dates reads as missing data rather than as a quiet Sunday.
    expect(lines[2], startsWith('2026-11-29,0,0'));
    expect(lines[3], ',,');
    // The period totals come off the series, not off the all-time figures in
    // the payload: this file is the period on screen.
    expect(lines[4], endsWith('520.5,6'));
  });

  testWidgets('quotes a field that would otherwise split the row', (
    tester,
  ) async {
    expect(escapeCsvField('Tbilisi'), 'Tbilisi');
    expect(escapeCsvField('Tbilisi, Georgia'), '"Tbilisi, Georgia"');
    expect(escapeCsvField('12" monitor'), '"12"" monitor"');
    expect(escapeCsvField('two\nlines'), '"two\nlines"');
  });

  testWidgets('starts with a byte-order mark so Excel reads Georgian', (
    tester,
  ) async {
    await pumpContext(tester);

    expect(salesCsvDocument(context: ctx, stats: stats()), startsWith('﻿'));
  });
}
