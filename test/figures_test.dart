import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/features/dashboard/behavior_screen.dart';
import 'package:komero_mobile/src/widgets/figures.dart';

Widget _page(num value, {double above = 0, bool still = false}) => MaterialApp(
  theme: komeroLightTheme,
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), disableAnimations: still),
    child: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(height: above),
            CountUp(value, format: (v) => '$v'),
            const SizedBox(height: 900),
          ],
        ),
      ),
    ),
  ),
);

int _shown(WidgetTester tester) => int.parse(
  tester
      .widget<Text>(
        find.descendant(of: find.byType(CountUp), matching: find.byType(Text)),
      )
      .data!,
);

void main() {
  testWidgets('a number counts up, and on from where it stands', (
    tester,
  ) async {
    await tester.pumpWidget(_page(1000));
    expect(_shown(tester), 0);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester), inExclusiveRange(0, 1000));

    await tester.pumpAndSettle();
    expect(_shown(tester), 1000);

    await tester.pumpWidget(_page(1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_shown(tester), inInclusiveRange(1000, 1200));

    await tester.pumpAndSettle();
    expect(_shown(tester), 1200);
  });

  testWidgets('below the fold it waits, showing the real number', (
    tester,
  ) async {
    await tester.pumpWidget(_page(1000, above: 700));
    await tester.pumpAndSettle();
    expect(_shown(tester), 1000);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -300),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_shown(tester), lessThan(1000));

    await tester.pumpAndSettle();
    expect(_shown(tester), 1000);
  });

  testWidgets('with animations off it is simply there', (tester) async {
    await tester.pumpWidget(_page(1000, still: true));
    await tester.pump();
    expect(_shown(tester), 1000);
  });

  test('the funnel marks the step that keeps the least', () {
    expect(FunnelBars.worstStep([222, 95, 10, 4, 0]), 4);
    expect(FunnelBars.worstStep([100, 50, 10, 8, 6]), 2);
    expect(FunnelBars.worstStep([5, 5, 5]), isNull);
    expect(FunnelBars.worstStep([0, 0, 0]), isNull);
  });
}
