import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/common.dart';

/// Every screen renders its failures through [ErrorState], so what it draws
/// for each kind of failure is worth pinning down: a dropped signal in a
/// stockroom must not look like a fault in the store.
void main() {
  Future<void> pumpError(WidgetTester tester, Object error) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        locale: const Locale('ka'),
        supportedLocales: kSupportedLocales,
        localizationsDelegates: const [
          L.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: ErrorState(error: error)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no signal is a wifi icon, not an alarm', (tester) async {
    final l = lookupL(const Locale('ka'));

    await pumpError(tester, ApiException(0, 'Network error'));

    expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
    // The client's own "Network error" never reaches the operator.
    expect(find.text(l.noConnection), findsOneWidget);
  });

  testWidgets('a refused request shows who is refusing', (tester) async {
    final l = lookupL(const Locale('ka'));

    await pumpError(
      tester,
      ApiException(403, 'Forbidden', errorCode: 'permission_denied'),
    );

    expect(find.byIcon(Icons.no_accounts_outlined), findsOneWidget);
    expect(find.text(l.permissionDenied), findsOneWidget);
  });

  testWidgets('nothing found is a search icon and keeps the reason', (
    tester,
  ) async {
    await pumpError(tester, ApiException(404, 'That location holds no stock.'));

    expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
    expect(find.text('That location holds no stock.'), findsOneWidget);
  });

  testWidgets('a server fault is the server, and says so in the operator\'s '
      'language', (tester) async {
    final l = lookupL(const Locale('ka'));

    await pumpError(tester, ApiException(500, 'ConnectionString error'));

    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    expect(find.text(l.serverProblem), findsOneWidget);
    // A stack-trace-flavoured backend message is not shown to a shop floor.
    expect(find.textContaining('ConnectionString'), findsNothing);
  });

  testWidgets('anything else is still the plain error', (tester) async {
    await pumpError(tester, ApiException(422, 'Quantity must be positive'));

    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.text('Quantity must be positive'), findsOneWidget);
  });
}
