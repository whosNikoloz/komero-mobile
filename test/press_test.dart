import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/widgets/common.dart';
import 'package:komero_mobile/src/widgets/press.dart';

double _target(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

void main() {
  Widget app(Widget child, {bool still = false}) => MaterialApp(
    theme: komeroLightTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('gives on touch, comes back on release and on a scroll', (
    tester,
  ) async {
    await tester.pumpWidget(app(const Press(child: Text('x'))));
    final at = tester.getCenter(find.text('x'));

    var finger = await tester.startGesture(at);
    await tester.pump();
    expect(_target(tester), lessThan(1));
    await finger.up();
    await tester.pump();
    expect(_target(tester), 1);

    finger = await tester.startGesture(at);
    await tester.pump();
    await finger.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(_target(tester), 1);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('stays put when less motion is asked for', (tester) async {
    await tester.pumpWidget(app(const Press(child: Text('x')), still: true));
    final finger = await tester.startGesture(tester.getCenter(find.text('x')));
    await tester.pump();
    expect(_target(tester), 1);
    await finger.up();
  });

  testWidgets('segments and buttons are set in the app font', (tester) async {
    await tester.pumpWidget(
      app(
        Column(
          children: [
            SegmentedSwitch(
              labels: const ['დღეს', '7 დღე'],
              selected: 0,
              onSelect: (_) {},
            ),
            FilledButton(onPressed: () {}, child: const Text('შენახვა')),
          ],
        ),
      ),
    );

    for (final label in ['დღეს', 'შენახვა']) {
      final style = DefaultTextStyle.of(tester.element(find.text(label))).style;
      expect(style.fontFamily, kFontFamily, reason: label);
      expect(style.fontFamilyFallback, kFontFallback, reason: label);
    }
  });

  List<String> listen(WidgetTester tester) {
    final felt = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add(call.arguments as String);
      }

      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    return felt;
  }

  testWidgets('the switch slides, ticks at each segment, chooses once', (
    tester,
  ) async {
    final felt = listen(tester);
    final chosen = <int>[];
    var at = 0;

    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, set) => SegmentedSwitch(
            labels: const ['A', 'B', 'C', 'D'],
            selected: at,
            onSelect: (i) => set(() => chosen.add(at = i)),
          ),
        ),
      ),
    );

    final to = tester.getCenter(find.text('D'));
    final finger = await tester.startGesture(tester.getCenter(find.text('A')));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(
        Offset((to.dx - tester.getCenter(find.text('A')).dx) / 12, 0),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(felt, List.filled(3, 'HapticFeedbackType.selectionClick'));
    expect(chosen, isEmpty);

    await finger.up();
    await tester.pumpAndSettle();
    expect(chosen, [3]);

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(chosen, [3, 1]);
  });

  testWidgets('a tap is felt, a scroll and a dead button are not', (
    tester,
  ) async {
    final felt = listen(tester);

    await tester.pumpWidget(
      app(
        ListView(
          children: [
            InkWell(onTap: () {}, child: const Text('row')),
            FilledButton(onPressed: () {}, child: const Text('go')),
            const FilledButton(onPressed: null, child: Text('off')),
            Switch(value: false, onChanged: ticked((_) {})),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );

    await tester.tap(find.text('row'));
    await tester.tap(find.text('go'));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(felt, hasLength(3));

    await tester.tap(find.text('off'), warnIfMissed: false);
    await tester.drag(find.text('go'), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(felt, hasLength(3));
  });

  testWidgets('an answer is felt as it appears', (tester) async {
    final felt = listen(tester);

    await tester.pumpWidget(
      app(
        TickMessenger(
          child: Scaffold(
            body: Builder(
              builder: (context) => GestureDetector(
                onTap: () => ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('saved'))),
                child: const Text('save'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('save'));
    await tester.pump();
    expect(find.text('saved'), findsOneWidget);
    expect(felt, ['HapticFeedbackType.mediumImpact']);
  });
}
