import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/common.dart';

void main() {
  testWidgets('a zoomable thumb opens its photo; one without a photo does not', (
    tester,
  ) async {
    Future<void> show(String? path) => tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        home: Scaffold(body: EntityThumb(path: path, zoomable: true)),
      ),
    );

    await show(null);
    await tester.tap(find.byType(EntityThumb), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(InteractiveViewer), findsNothing);

    await show('https://img.test/p.jpg');
    await tester.tap(find.byType(EntityThumb));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
