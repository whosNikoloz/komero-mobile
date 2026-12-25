import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/sheet.dart';

void main() {
  // The answer lands while the sheet is still sliding away, and the keyboard
  // leaving rebuilds the field: a controller disposed by then turned it red.
  testWidgets('a prompt survives its own close animation', (tester) async {
    String? answer;

    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await promptSheet(
                context,
                title: 'Counted',
                label: 'Quantity',
                confirmLabel: 'Save',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' 12 ');
    await tester.tap(find.text('Save'));
    await tester.pump();

    for (var i = 5; i >= 0; i--) {
      tester.view.viewInsets = FakeViewPadding(bottom: i * 100);
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
    }

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(answer, '12');
    expect(find.byType(TextField), findsNothing);
  });
}
