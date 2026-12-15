import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/features/auth/lock_screen.dart';
import 'package:komero_mobile/src/features/auth/pin_pad.dart';

/// A test has no local_auth plugin behind it, so "does this device support a
/// biometric" is never answered here — which is the same path a real phone
/// takes when the platform is slow to answer on a cold start. Both tests below
/// run on it deliberately.
Widget _app(Widget child) => MaterialApp(
      theme: komeroLightTheme,
      locale: const Locale('en'),
      supportedLocales: kSupportedLocales,
      localizationsDelegates: const [
        L.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );

void main() {
  testWidgets('says it is checking on the very first frame', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: _Harness()));

    // One frame, deliberately not settled: this is what an operator sees behind
    // the Face ID sheet, which iOS can raise before the screen is composited. A
    // bare background here was the "white screen" on unlock.
    await tester.pump();

    expect(find.text('Checking…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Nothing to tap while the system is being asked.
    expect(find.text('Unlock'), findsNothing);

    // The screen's bound on the availability question is a real timer, and the
    // harness will not let one outlive the tree.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a phone with neither biometric nor PIN still has a way off', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: _Harness()));

    // Past the screen's bound on the availability question: an unanswered
    // platform must not leave a spinner with no way out.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    // No prompt to raise and no pad to type into. Without the sign-out this is
    // a lock with nothing at all to get through it.
    expect(find.byType(PinPad), findsNothing);
    expect(find.text('Unlock'), findsNothing);
    expect(find.text('This phone has no Face ID and no PIN.'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Harness extends StatelessWidget {
  const _Harness();

  @override
  Widget build(BuildContext context) => _app(const LockScreen());
}
