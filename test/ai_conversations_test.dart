import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/dashboard/ai_conversations_screen.dart';
import 'package:komero_mobile/src/models/order.dart';
import 'package:komero_mobile/src/models/stats.dart';

class _Stats extends StatsRepository {
  _Stats({this.repeat = 1}) : super(KomeroApi(SessionController()));

  /// How many times over the chat runs, for one longer than the screen.
  final int repeat;

  final asked = <String>[];

  @override
  Future<Paged<AiConversationSummary>> aiConversations({
    DateTime? from,
    DateTime? to,
    AiConversationFilter filter = AiConversationFilter.all,
    String search = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    asked.add(search);

    return Paged.fromJson({
      'page': 1,
      'pageSize': 20,
      'total': 1,
      'data': [
        {
          'conversationId': 'c1',
          'lastAt': '2026-12-20T10:00:00Z',
          'turns': 2,
          'firstQuestion': 'გაქვთ ზამთრის ბათინკი?',
          'turnsWithoutProducts': 1,
          'errors': 1,
          'ordered': true,
        },
      ],
    }, AiConversationSummary.fromJson);
  }

  @override
  Future<AiConversation> aiConversation(String id) async =>
      AiConversation.fromJson({
        'device': 'mobile',
        'ordered': true,
        'turns': [
          for (var i = 0; i < repeat; i++) ...[
            {
              'at': '2026-12-20T10:00:00Z',
              'question': 'გაქვთ ზამთრის ბათინკი?',
              'answer': 'დიახ, **ორი** მოდელი:\n- შავი\n- [ყავისფერი](/p/1)',
              'products': [
                {'productId': 'p1', 'name': 'ბათინკი სანტა', 'image': null},
                {'productId': 'p2', 'name': null},
              ],
              'outcome': 'ok',
              'latencyMs': 1840,
            },
            {
              'at': '2026-12-20T10:01:00Z',
              'question': 'რა ღირს მიტანა?',
              'answer': null,
              'outcome': 'error',
              'latencyMs': 900,
            },
          ],
        ],
      });
}

void main() {
  test('the marks the assistant writes are not shown', () {
    final spans = markdownSpans('## თავი\n* ერთი **მსხვილი** [ბმული](/x)');

    expect(spans.map((s) => s.text).join(), 'თავი\n•  ერთი მსხვილი ბმული');
    expect(
      [
        for (final s in spans)
          if (s.style != null) s.text,
      ],
      ['თავი', 'მსხვილი'],
    );
  });

  testWidgets('a chat opens from the list and reads as it went', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final stats = _Stats();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [statsRepositoryProvider.overrideWithValue(stats)],
        child: MaterialApp(
          theme: komeroLightTheme,
          locale: const Locale('ka'),
          supportedLocales: kSupportedLocales,
          localizationsDelegates: const [
            L.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AiConversationsScreen(search: 'ბათინკი'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(stats.asked, ['ბათინკი']);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('გაქვთ ზამთრის ბათინკი?'));
    await tester.pumpAndSettle();

    expect(find.text('ბათინკი სანტა'), findsOneWidget);
    expect(find.text('წაშლილი პროდუქტი'), findsOneWidget);
    expect(find.text('პასუხი არ არის: AI-მ ვერ უპასუხა.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long chat has a way to its end, a short one does not', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    for (final repeat in [1, 12]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(repeat),
          overrides: [
            statsRepositoryProvider.overrideWithValue(_Stats(repeat: repeat)),
          ],
          child: MaterialApp(
            theme: komeroLightTheme,
            locale: const Locale('ka'),
            supportedLocales: kSupportedLocales,
            localizationsDelegates: const [
              L.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const AiConversationScreen(conversationId: 'c1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final down = find.byType(FloatingActionButton);

      if (repeat == 1) {
        expect(down, findsNothing);
        continue;
      }

      await tester.tap(down);
      await tester.pumpAndSettle();

      final view = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(view.controller!.position.extentAfter, 0);
      // Nothing left to go down to.
      expect(down, findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
