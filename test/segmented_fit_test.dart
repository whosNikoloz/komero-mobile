import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/common.dart';

/// The segmented switch replaced two sideways-scrolling chip rows, which it
/// can only do if the labels survive being four to a phone's width.
///
/// These cannot assert that a label *looks* right — a widget test paints in a
/// placeholder font where every glyph is a square em, so Georgian measures far
/// wider here than on a device. What they can assert is that nothing is lost:
/// the label scales down, it is never cut to an ellipsis, and it stays on one
/// line. That holds in any font, which is the point.
void main() {
  Future<void> pumpSwitch(
    WidgetTester tester,
    List<String> labels, {
    double width = 336, // a 360dp phone, less the 12dp gutters both callers use
  }) async {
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
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: SegmentedSwitch(
                labels: labels,
                selected: 1,
                onSelect: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectWholeWords(WidgetTester tester, List<String> labels) {
    for (final label in labels) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));

      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: '"$label" was cut off instead of scaled down',
      );
      expect(
        paragraph.size.height,
        lessThan(SegmentedSwitch.height),
        reason: '"$label" wrapped to a second line',
      );
    }
  }

  testWidgets('the period labels survive four to a row', (tester) async {
    final l = lookupL(const Locale('ka'));
    final labels = [
      l.today,
      l.rangeDaysShort(7),
      l.rangeDaysShort(30),
      l.rangeDaysShort(90),
    ];

    await pumpSwitch(tester, labels);
    expectWholeWords(tester, labels);
  });

  testWidgets('the search scopes survive four to a row', (tester) async {
    final l = lookupL(const Locale('ka'));
    final labels = [l.all, l.products, l.orders, l.navigation];

    await pumpSwitch(tester, labels);
    expectWholeWords(tester, labels);
  });

  testWidgets('the stock filters survive the branch pill beside them', (
    tester,
  ) async {
    final l = lookupL(const Locale('ka'));
    final labels = [l.allStock, l.lowStock, l.outOfStock];

    // 336dp less the branch pill and its gap: what the balances list leaves
    // the control on a multi-branch store.
    await pumpSwitch(tester, labels, width: 336 - 70);
    expectWholeWords(tester, labels);
  });

  testWidgets('and on the narrowest phone anyone still carries', (
    tester,
  ) async {
    final l = lookupL(const Locale('ka'));
    final labels = [l.all, l.products, l.orders, l.navigation];

    // 320dp: an iPhone SE 1st gen, less the gutters.
    await pumpSwitch(tester, labels, width: 296);
    expectWholeWords(tester, labels);
  });
}
