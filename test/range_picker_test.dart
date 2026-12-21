import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/features/dashboard/range_picker_sheet.dart';
import 'package:komero_mobile/src/features/dashboard/stats_range.dart';

/// The two-tap state machine behind the range sheet: the first tap opens a
/// range at one day, the second closes it — and Apply stays dead in between.
void main() {
  testWidgets('two taps pick a range, Apply only once both ends are set', (
    tester,
  ) async {
    StatsRange? picked;
    final start = DateTime.now().subtract(const Duration(days: 40));

    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        supportedLocales: kSupportedLocales,
        localizationsDelegates: const [
          L.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  picked = await showStatsRangeSheet(
                    context,
                    StatsRange.custom(
                      DateTime(start.year, start.month, start.day),
                      DateTime(start.year, start.month, start.day + 3),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final apply = find.widgetWithText(FilledButton, 'Apply');
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);

    // The sheet opens on the month holding the end of the range, so days 10
    // and 14 of that month are both on screen.
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(apply).onPressed,
      isNull,
      reason: 'one endpoint is not a range',
    );

    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();

    await tester.tap(apply);
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.from.day, 10);
    expect(picked!.to.day, 14);
    expect(picked!.days, 5);
    expect(picked!.preset, RangePreset.custom);
  });

  testWidgets('a quick span fills both ends and ends today', (tester) async {
    StatsRange? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        supportedLocales: kSupportedLocales,
        localizationsDelegates: const [
          L.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async => picked = await showStatsRangeSheet(
                  context,
                  StatsRange.preset(RangePreset.days90),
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

    await tester.tap(find.text('1 week'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();

    final today = DateUtils.dateOnly(DateTime.now());

    expect(picked, isNotNull);
    // A week back from today, today included: 7 days ago .. today.
    expect(picked!.days, 8);
    expect(picked!.to, today);
    expect(picked!.from, today.subtract(const Duration(days: 7)));
  });
}
