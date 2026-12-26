import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/net/response_cache.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/features/inventory/paged_list.dart';
import 'package:komero_mobile/src/models/order.dart' show Paged;
import 'package:komero_mobile/src/widgets/figures.dart';

Widget _app(Widget child) => MaterialApp(
  theme: komeroLightTheme,
  locale: const Locale('ka'),
  supportedLocales: L.supportedLocales,
  localizationsDelegates: L.localizationsDelegates,
  home: MediaQuery(
    data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
    child: Scaffold(body: child),
  ),
);

Paged<String> _page(int page, {String mark = '', int total = 60}) => Paged(
  page: page,
  pageSize: 30,
  total: total,
  data: [for (var i = 0; i < 30; i++) 'row ${(page - 1) * 30 + i}$mark'],
);

PagedList<String> _list({
  required Future<Paged<String>> Function(int) fetch,
  Stream<Paged<String>> Function()? live,
}) => PagedList<String>(
  fetch: fetch,
  firstLive: live,
  emptyMessage: 'empty',
  itemBuilder: (_, row) => SizedBox(height: 60, child: Text(row)),
);

void main() {
  testWidgets('a list opens on the saved copy and swaps in the fresh one', (
    tester,
  ) async {
    final pages = StreamController<Paged<String>>();

    await tester.pumpWidget(
      _app(_list(fetch: (n) async => _page(n), live: () => pages.stream)),
    );
    pages.add(_page(1, mark: ' old'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('row 0 old'), findsOneWidget);

    pages.add(_page(1));
    await pages.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('row 0'), findsOneWidget);
    expect(find.text('row 0 old'), findsNothing);
  });

  testWidgets('the next page comes by itself, once', (tester) async {
    final asked = <int>[];

    await tester.pumpWidget(
      _app(
        _list(
          fetch: (n) async {
            asked.add(n);

            return _page(n);
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(asked, [1], reason: 'not before the end is near');

    await tester.scrollUntilVisible(
      find.text('row 59'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(asked, [1, 2]);
  });

  testWidgets('a pull that fails keeps the rows and says so', (tester) async {
    var ok = true;

    await tester.pumpWidget(
      _app(
        _list(
          fetch: (n) async =>
              ok ? _page(n, total: 30) : throw ApiException(500, 'no luck'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    ok = false;
    await tester.fling(find.text('row 1'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsOneWidget);
    expect(find.text('no luck'), findsOneWidget);
  });

  test('the cache on disk drops what is old and what is too much', () async {
    final dir = await Directory.systemTemp.createTemp('komero_prune');
    addTearDown(() => dir.delete(recursive: true));

    for (final (name, days) in [('a', 0), ('b', 1), ('c', 2), ('d', 20)]) {
      final file = File('${dir.path}/$name.json')..writeAsStringSync('{}');
      file.setLastModifiedSync(DateTime.now().subtract(Duration(days: days)));
    }

    List<String> left() =>
        [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();

    await ResponseCache.prune(dir);
    expect(left(), ['a.json', 'b.json', 'c.json']);

    await ResponseCache.prune(dir, keep: 2);
    expect(left(), ['a.json', 'b.json']);
  });

  test('the line never dips below a quiet day', () {
    final box = trendPath(const [
      Offset(0, 100),
      Offset(10, 100),
      Offset(20, 5),
      Offset(30, 100),
      Offset(40, 100),
    ]).getBounds();

    expect(box.top, greaterThanOrEqualTo(4.99));
    expect(box.bottom, lessThanOrEqualTo(100.01));
  });

  testWidgets('a finger on the chart picks the day, lifting lets go', (
    tester,
  ) async {
    final picks = <int?>[];

    await tester.pumpWidget(
      _app(
        TrendChart(
          days: [for (var d = 1; d <= 5; d++) DateTime(2026, 12, d)],
          values: const [1, 4, 2, 8, 3],
          onPick: picks.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final box = tester.getRect(find.byType(LayoutBuilder).last);
    final finger = await tester.startGesture(box.centerLeft);
    await tester.pump(const Duration(milliseconds: 200));
    await finger.moveTo(box.center);
    await finger.moveTo(box.centerRight - const Offset(1, 0));
    await finger.up();
    await tester.pumpAndSettle();

    expect(picks.first, 0);
    expect(picks, contains(4));
    expect(picks.last, isNull);
    expect(tester.takeException(), isNull);
  });
}
