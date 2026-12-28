import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/prefs.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/admin_repositories.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart'
    show meProvider;
import 'package:komero_mobile/src/features/store/blog_edit_screen.dart';
import 'package:komero_mobile/src/features/store/blog_screen.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/widgets/editor.dart';

const _content =
    '<h2 style="text-align:center">სანთლები</h2><p>ტექსტი</p>'
    '<table><tbody><tr><td>ცხრილი</td></tr></tbody></table>';

class _Blog implements BlogRepository {
  _Blog({this.broken = false});

  final bool broken;
  bool publishFails = false;
  final created = <Map<String, dynamic>>[];
  final updated = <Map<String, dynamic>>[];
  final published = <String>[];

  @override
  Future<List<BlogPost>> posts({String search = '', BlogStatus? status}) async =>
      [
        for (final s in ['Draft', 'Published', 'Archived'])
          BlogPost.fromJson({
            'id': s,
            'title': 'პოსტი $s',
            'status': s,
            // An archived post was published once.
            'publishedAt': s == 'Draft' ? null : '2026-12-01T00:00:00Z',
          }),
      ];

  @override
  Future<BlogPost> post(String id) async {
    if (broken) throw ApiException(500, 'boom');

    return BlogPost.fromJson({
      'id': id,
      'title': 'ძველი',
      'slug': 'old',
      'content': _content,
      'excerpt': 'მოკლედ',
      'coverImage': 'https://img.komero.ge/c.jpg',
      'status': 'Published',
      'isFeatured': true,
      'authorId': 'author',
      'metaTitle': 'მეტა',
      'categories': [
        {'id': 'c1', 'name': 'რჩევები'},
      ],
      'tags': [
        {'id': 't1', 'name': 'სახლი'},
      ],
      'translations': {
        'ka': {'title': 'ძველი'},
        'en': {'title': 'Old', 'content': '<p>Text</p>'},
      },
    });
  }

  @override
  Future<String> createPost(Map<String, dynamic> body) async {
    created.add(body);

    return 'new';
  }

  @override
  Future<void> updatePost(String id, Map<String, dynamic> body) async =>
      updated.add(body);

  @override
  Future<void> publish(String id) async {
    if (publishFails) throw ApiException(500, 'boom');

    published.add(id);
  }

  @override
  Future<List<BlogTerm>> categories() async => const [
    BlogTerm(id: 'c1', name: 'რჩევები'),
    BlogTerm(id: 'c2', name: 'იდეები'),
  ];

  @override
  Future<List<BlogTerm>> tags() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<L> _pump(WidgetTester tester, _Blog blog, Widget home) async {
  tester.view.physicalSize = const Size(1080, 6600);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        blogRepositoryProvider.overrideWithValue(blog),
        storeLanguagesProvider.overrideWith(
          (ref) => Stream.value([
            StoreLanguage.fromJson({
              'code': 'ka',
              'name': 'ქართული',
              'isDefault': true,
            }),
            StoreLanguage.fromJson({'code': 'en', 'name': 'English'}),
          ]),
        ),
        meProvider.overrideWith(
          (ref) => Stream.value(
            Me(
              userId: 'me',
              email: 'demo@komero.ge',
              username: 'demo',
              globalRole: 'Client',
              isPlatformAdmin: false,
              tenant: TenantMembership(
                tenantId: 't1',
                role: 'Owner',
                permissions: const [],
              ),
            ),
          ),
        ),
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
        home: home,
      ),
    ),
  );

  // Not pumpAndSettle: the cover never finishes loading in a test.
  await _frames(tester);

  return L.of(tester.element(find.byType(home.runtimeType)));
}

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('changing the title keeps everything else', (tester) async {
    final blog = _Blog();
    final l = await _pump(tester, blog, const BlogEditScreen(postId: 'p1'));

    await tester.enterText(find.widgetWithText(TextField, l.title), 'ახალი');
    await tester.tap(find.text('იდეები'));
    await tester.tap(find.text(l.save));
    await _frames(tester);

    expect(tester.takeException(), isNull);

    final body = blog.updated.single;

    expect(body['title'], 'ახალი');
    expect(body['content'], _content);
    expect(body['excerpt'], 'მოკლედ');
    expect(body['slug'], 'old');
    expect(body['coverImage'], 'https://img.komero.ge/c.jpg');
    expect(body['isFeatured'], true);
    expect(body['authorId'], 'author');
    expect(body['metaTitle'], 'მეტა');
    expect(body['categoryIds'], ['c1', 'c2']);
    expect(body['tagIds'], ['t1']);
    // The store language's own entry would otherwise hide the new title.
    expect(body['translations'], {
      'ka': {'Title': 'ახალი'},
      'en': {'title': 'Old', 'content': '<p>Text</p>'},
    });
  });

  testWidgets('a translation is typed in the same fields', (tester) async {
    final blog = _Blog();
    final l = await _pump(tester, blog, const BlogEditScreen(postId: 'p1'));

    await tester.tap(find.text('English'));
    await _frames(tester);
    await tester.enterText(find.widgetWithText(TextField, l.title), 'New');
    await tester.tap(find.text(l.save));
    await _frames(tester);

    final body = blog.updated.single;

    expect(body['title'], 'ძველი');
    expect((body['translations'] as Map)['en'], {
      'Title': 'New',
      'content': '<p>Text</p>',
    });
  });

  testWidgets('the text opens in the editor and comes back whole', (
    tester,
  ) async {
    final blog = _Blog();
    final l = await _pump(tester, blog, const BlogEditScreen(postId: 'p1'));

    await tester.tap(find.byType(EditorRow));
    await _frames(tester);

    final field = find.byWidgetPredicate(
      (w) => w is TextField && w.controller!.text.startsWith('## სანთლები'),
    );

    expect(field, findsOneWidget);
    expect(find.textContaining('ცხრილი'), findsOneWidget);

    await tester.enterText(field, '## სანთლები\n\nსხვა ტექსტი');
    await tester.ensureVisible(find.byTooltip(l.formatNumberedList));
    await tester.pump();
    await tester.tap(find.byTooltip(l.formatNumberedList));
    await tester.pump();
    await tester.tap(find.text(l.done));
    await _frames(tester);
    await tester.tap(find.text(l.save));
    await _frames(tester);

    expect(tester.takeException(), isNull);
    expect(
      blog.updated.single['content'],
      _content.replaceFirst('<p>ტექსტი</p>', '<ol><li>სხვა ტექსტი</li></ol>'),
    );
  });

  testWidgets('a post that did not load cannot be saved over', (tester) async {
    final l = await _pump(
      tester,
      _Blog(broken: true),
      const BlogEditScreen(postId: 'p1'),
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.text(l.save), findsNothing);
  });

  testWidgets('publishing again after a failure does not write a second post', (
    tester,
  ) async {
    final blog = _Blog()..publishFails = true;
    final l = await _pump(tester, blog, const BlogEditScreen());

    // Nothing written yet: nothing to save.
    await tester.tap(find.text(l.publish));
    await _frames(tester);
    expect(blog.created, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, l.title), 'ახალი');
    await tester.tap(find.byType(EditorRow));
    await _frames(tester);
    await tester.enterText(find.byType(TextField).last, 'ტექსტი');
    await tester.tap(find.text(l.done));
    await _frames(tester);

    await tester.tap(find.text(l.publish));
    await _frames(tester);
    blog.publishFails = false;
    await tester.tap(find.text(l.publish));
    await _frames(tester);

    expect(blog.created.single['content'], '<p>ტექსტი</p>');
    expect(blog.created.single['authorId'], 'me');
    expect(blog.updated, hasLength(1));
    expect(blog.published, ['new']);
  });

  testWidgets('the list tells drafts, published and archived apart', (
    tester,
  ) async {
    final l = await _pump(tester, _Blog(), const BlogScreen());

    expect(find.text(l.statusDraft), findsOneWidget);
    expect(find.text(l.published), findsOneWidget);
    expect(find.text(l.statusArchived), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
