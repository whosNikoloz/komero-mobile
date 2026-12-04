import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/app_scaffold.dart';
import 'package:komero_mobile/src/widgets/skeleton.dart';

/// The loading state used to end two thirds of the way down the page: the
/// rounded sheet sized itself to its child, and a skeleton is a Column that
/// sizes itself to its rows. What showed through the gap was the dark app
/// header, which reads as a half-drawn screen.
void main() {
  Widget app(Widget child) => MaterialApp(
    theme: komeroLightTheme,
    home: MediaQuery(
      // Reduced motion: the sweep repeats forever, and pumpAndSettle waits
      // for it.
      data: const MediaQueryData(disableAnimations: true),
      child: child,
    ),
  );

  testWidgets('the page sheet fills the viewport under a short body', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      app(
        const AppScaffold(
          title: 'Orders',
          // Deliberately tiny: whatever the body is, the sheet behind it is
          // the page.
          body: SizedBox(height: 40),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sheet = tester.getRect(
      find.descendant(
        of: find.byType(AppScaffold),
        matching: find.byType(Container).first,
      ),
    );

    // Everything below the app bar belongs to the sheet.
    expect(sheet.height, greaterThan(600));
  });

  testWidgets('a skeleton list draws enough rows to reach the bottom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      app(const AppScaffold(title: 'Orders', body: SkeletonList())),
    );
    await tester.pumpAndSettle();

    final bones = tester.widgetList(find.byType(SkeletonBar)).length;

    // Three bars to a row, eight rows by default; a 780dp-tall phone fits
    // more than eight, and the point of the fix is that it draws them.
    expect(bones, greaterThan(8 * 3));
  });

  testWidgets('a skeleton list inside a scroll view keeps its given rows', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ListView(
            children: const [SkeletonList(rows: 3, padding: EdgeInsets.zero)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Three bars per row, and no attempt to fill a box that has no bottom.
    expect(tester.widgetList(find.byType(SkeletonBar)).length, 9);
  });
}
