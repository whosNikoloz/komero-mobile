import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/net/offline_queue.dart';
import 'package:komero_mobile/src/core/net/response_cache.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart'
    show meProvider;
import 'package:komero_mobile/src/features/inventory/inventory_screen.dart'
    show locationsProvider, transferDestinationsProvider;
import 'package:komero_mobile/src/features/inventory/quantity_saver.dart';
import 'package:komero_mobile/src/features/inventory/scan_pane.dart';
import 'package:komero_mobile/src/features/inventory/transfer_detail_screen.dart';
import 'package:komero_mobile/src/features/inventory/transfer_screen.dart';
import 'package:komero_mobile/src/features/inventory/transfers_screen.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/widgets/common.dart' show EntityThumb;
import 'package:komero_mobile/src/widgets/offline_banner.dart';

const _longName = 'ძალიან გრძელი ფილიალის სახელი რომელიც ერთ ხაზში არ ეტევა';

/// The endpoints of one transfer, behind the real client and repository.
class _Server implements HttpClientAdapter {
  _Server(this.status, {this.ordered = 10, this.sent});

  String status;
  int ordered;
  int? sent;
  int? arrived;
  int available = 100;
  bool offline = false;

  /// Renewed by every correction.
  int version = 1;

  String get _seen => '2026-12-28T07:40:46.77784${version}Z';

  /// `PUT lines {"p1":9}` and so on, reads left out.
  final log = <String>[];

  Map<String, dynamic> get _transfer => {
    'id': 't1',
    'status': status,
    'fromLocationId': 'w',
    'fromLocationName': _longName,
    'toLocationId': 's',
    'toLocationName': 'Shop',
    'createdAt': '2026-12-26T00:05:45Z',
    'createdBy': 'user@store.ge (f23)',
    'products': 1,
    'submittedAt': _seen,
    'collectedAt': _seen,
  };

  Map<String, dynamic> get _product => {
    'productId': 'p1',
    'name': 'Lamp $_longName $_longName',
    'sku': 'L1',
    'cells': [
      {'locationId': 'w', 'hasRow': true, 'available': available},
      {'locationId': 's', 'hasRow': true, 'available': 0},
    ],
  };

  Map<String, dynamic> get _view => {
    'transfer': _transfer,
    'locations': [
      {'id': 'w', 'name': _longName, 'isActive': true},
      {'id': 's', 'name': 'Shop', 'isActive': true},
      {'id': 'x', 'name': 'Third $_longName', 'isActive': true},
    ],
    'lines': [
      if (ordered > 0)
        {
          ..._product,
          'ordered': ordered,
          'sent': sent,
          'arrived': arrived,
          'difference': status == 'received' ? arrived! - ordered : null,
        },
    ],
  };

  (int, Object?) _answer(RequestOptions o) {
    final action = o.path.split('/').last;
    final body = (o.data as Map?)?.cast<String, dynamic>() ?? const {};

    if (o.method == 'GET') {
      return switch (action) {
        'stock-transfer-orders' => (
          200,
          {
            'items': [_transfer],
            'total': 1,
            'page': 1,
            'pageSize': 50,
          },
        ),
        'products' => (
          200,
          {
            'items': [_product],
            'total': 1,
            'page': 1,
            'pageSize': 50,
          },
        ),
        _ => (200, _view),
      };
    }

    log.add(
      '${o.method} $action'
      '${body['lines'] == null ? '' : ' ${(body['lines'] as List).single['quantity']}'}',
    );

    if (body['status'] != null && body['status'] != status) {
      return (
        409,
        {'errorCode': 'transfer_step_finished', 'message': 'finished'},
      );
    }

    final seen = body['seen'] ?? o.queryParameters['seen'];

    if (seen != null && seen != _seen ||
        seen == null && (action == 'collect' || action == 'receive')) {
      return (409, {'errorCode': 'transfer_changed', 'message': 'changed'});
    }

    // Taken out of the order meanwhile.
    if (action == 'lines' && status == 'submitted' && ordered == 0) {
      return (404, {'errorCode': 'product_not_in_transfer', 'message': 'no'});
    }

    switch (action) {
      case 'stage':
        final q = (body['lines'] as List).single['quantity'] as int;

        if (status == 'submitted') {
          ordered = q;
        } else {
          if (q - sent! > available) {
            return (409, {'errorCode': 'insufficient_stock', 'message': 'no'});
          }

          available -= q - sent!;
          sent = q;
        }
        version++;
      case 'lines':
        final q = (body['lines'] as List).single['quantity'] as int?;

        if (status == 'draft') ordered = q ?? 0;
        if (status == 'submitted') sent = q;
        if (status == 'collected') arrived = q;

        return (200, {'status': status, 'lines': []});
      case 'scan':
        final total = status == 'submitted'
            ? sent = (sent ?? 0) + 1
            : arrived = (arrived ?? 0) + 1;

        return (200, {'productId': 'p1', 'quantity': total});
      case 'submit':
        status = 'submitted';
      case 'collect':
        if ((sent ?? 0) > available) {
          return (409, {'errorCode': 'insufficient_stock', 'message': 'no'});
        }

        sent ??= 0;
        status = 'collected';
      case 'receive':
        arrived ??= 0;
        status = 'received';
    }

    return (200, _view);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }

    final (code, body) = _answer(options);

    return ResponseBody.fromString(
      jsonEncode(body),
      code,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Session extends SessionController {
  @override
  String? get domain => 'shop.ge';

  @override
  String? get token => null;
}

/// p0 to p4, each with as many units at the sender as its number; p3 is not in
/// category `c`, and the even ones are of brand `b1`.
class _Catalog implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final query = options.queryParameters;
    final ids = [
      for (var i = 0; i < 5; i++)
        if ((query['categoryId'] == null || i != 3) &&
            (query['brandId'] == null ||
                (query['brandId'] == 'b1') == i.isEven))
          i,
    ];

    return ResponseBody.fromString(
      jsonEncode({
        'page': 1,
        'pageSize': query['pageSize'],
        'total': ids.length,
        'items': [
          for (final i in ids)
            {
              'productId': 'p$i',
              'name': 'P$i',
              'cells': [
                {'locationId': 'w', 'available': i},
                {'locationId': 's', 'available': i.isEven ? 0 : 9 - i},
              ],
            },
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

KomeroApi _api(_Server server) =>
    KomeroApi(_Session())..dio.httpClientAdapter = server;

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  List<String> own = const ['w', 's'],
  List<String>? permissions,
  Widget home = const TransferDetailScreen(transferId: 't1'),
}) async {
  // A small phone, where a long name has the least room.
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final branches = [
    for (final id in ['w', 's', 'x'])
      StockLocation.fromJson({
        'id': id,
        'name': 'Branch $id',
        'isActive': true,
      }),
  ];

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiProvider.overrideWithValue(_api(server)),
        brandsProvider.overrideWith((ref) => Stream.value([])),
        locationsProvider.overrideWith(
          (ref) => Stream.value([
            for (final b in branches)
              if (own.contains(b.id)) b,
          ]),
        ),
        transferDestinationsProvider.overrideWith((ref) async => branches),
        meProvider.overrideWith(
          (ref) => Stream.value(
            Me(
              userId: 'u',
              email: 'u@store.ge',
              globalRole: 'Client',
              isPlatformAdmin: false,
              tenant: TenantMembership(
                tenantId: 't',
                role: permissions == null ? 'Owner' : 'Member',
                permissions: permissions ?? const [],
              ),
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: komeroLightTheme,
        locale: const Locale('ka'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        home: home,
      ),
    ),
  );
  // The list looks for its saved copy on the real disk first, which only
  // answers outside the fake clock.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

/// The quantity field; the search box above it is the first one.
Finder get _quantity => find.byType(TextField).last;

/// [WidgetTester.pumpAndSettle] for a parked write: the queue file is real I/O,
/// which only moves outside the fake clock.
Future<void> _settleQueue(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A place for the queue's file.
  final dir = Directory.systemTemp.createTempSync('komero_queue');

  setUpAll(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        ),
  );
  tearDownAll(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows still holds a file the app was writing.
    }
  });
  setUp(() async {
    KomeroApi.offline.value = false;
    await ResponseCache.clear();
    // Its folder has to be opened outside a widget test's fake clock.
    await ResponseCache.write('open', true);
    await OfflineQueue.clear();
  });

  group('saving', () {
    test('waits out the typing and keeps what failed', () async {
      final sent = <Map<String, int?>>[];
      var fail = true;
      final saver = QuantitySaver(
        (lines) async {
          if (fail) throw ApiException(500, 'no');
          sent.add(lines);
        },
        onChanged: () {},
        delay: Duration.zero,
      );

      saver.set('p1', 1);
      saver.set('p1', 12);
      expect(await saver.flush(), isFalse);
      expect(saver.isWaiting('p1'), isTrue);

      fail = false;
      expect(await saver.flush(), isTrue);
      expect(sent, [
        {'p1': 12},
      ]);
      expect(saver.error, isNull);
      expect(saver.isEmpty, isTrue);
    });

    test('a number typed during a save goes out after it', () async {
      final sent = <int?>[];
      final gate = Completer<void>();
      final saver = QuantitySaver((lines) async {
        sent.add(lines['p1']);
        if (sent.length == 1) await gate.future;
      }, onChanged: () {});

      saver.set('p1', 1);
      final done = saver.flush();
      saver.set('p1', null);
      gate.complete();

      expect(await done, isTrue);
      expect(await saver.flush(), isTrue);
      expect(sent, [1, null]);
    });
  });

  test('a scan waits behind a save that is still offline', () async {
    final server = _Server('submitted')..offline = true;
    final repo = InventoryRepository(_api(server));

    await expectLater(
      repo.saveTransferLines('t1', TransferStatus.submitted, {
        'p1': 5,
      }, label: 'x'),
      throwsA(isA<WriteQueued>()),
    );
    await expectLater(
      repo.scanTransfer('t1', TransferStatus.submitted, 'code'),
      throwsA(isA<WriteQueued>()),
    );
    expect(await repo.drainTransfer('t1'), isFalse);

    server.offline = false;

    // Not 5: the parked save went first, then the parked scan, then this one.
    final scan = await repo.scanTransfer('t1', TransferStatus.submitted, 'c');

    expect(scan.quantity, 7);
    expect(server.log, ['PUT lines 5', 'POST scan', 'POST scan']);
  });

  test('offline, a transfer opens as it was left', () async {
    final server = _Server('submitted');
    final repo = InventoryRepository(_api(server));
    Future<int?> sent() async => (await repo.transfer('t1')).lines.single.sent;
    Future<void> save(int quantity) => repo.saveTransferLines(
      't1',
      TransferStatus.submitted,
      {'p1': quantity},
      label: 'x',
    );

    expect(await sent(), isNull);
    await save(3);

    server.offline = true;
    expect(await sent(), 3, reason: 'saved online, not read again since');
    expect(KomeroApi.offline.value, isTrue);

    await expectLater(save(5), throwsA(isA<WriteQueued>()));
    await expectLater(
      repo.scanTransfer('t1', TransferStatus.submitted, 'L1'),
      throwsA(isA<WriteQueued>()),
    );
    expect(await sent(), 6, reason: 'parked: 5 typed, then one scanned');

    server.offline = false;
    expect(await repo.drainTransfer('t1'), isTrue);
    expect(await sent(), 6);
    expect(server.sent, 6);
    expect(KomeroApi.offline.value, isFalse);
  });

  testWidgets('the banner shows while offline, and the app keeps its state', (
    tester,
  ) async {
    var pings = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: komeroLightTheme,
        locale: const Locale('ka'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        builder: (_, child) => OfflineBanner(
          ping: () async {
            if (++pings == 2) KomeroApi.offline.value = false;
          },
          child: child!,
        ),
        home: const Scaffold(body: TextField()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'typed');
    expect(find.byIcon(LucideIcons.wifi_off), findsNothing);

    KomeroApi.offline.value = true;
    await tester.pump();
    expect(find.textContaining('ოფლაინ'), findsOneWidget);
    expect(find.text('typed'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.byIcon(LucideIcons.wifi_off), findsNothing);
    expect(find.text('typed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a held box is one unit, shown again it is two', () {
    final gate = ScanGate();
    final t = DateTime(2026);
    DateTime at(int ms) => t.add(Duration(milliseconds: ms));

    expect(gate.accepts('a', at(0)), isTrue);
    for (var ms = 250; ms <= 5000; ms += 250) {
      expect(gate.accepts('a', at(ms)), isFalse);
    }
    expect(gate.accepts('b', at(5000)), isTrue);
    expect(gate.accepts('a', at(6300)), isTrue);
  });

  testWidgets('ordered 10, sent 9, arrived 8, all by typing', (tester) async {
    final server = _Server('draft', ordered: 0);

    await _open(tester, server);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: 'an empty order cannot be sent',
    );

    // Finishing does not wait for the autosave, it does it.
    for (final (quantity, button) in [
      ('10', 'საწყობში გაგზავნა'),
      ('9', 'შეგროვება დასრულდა'),
      ('8', 'დათვლა დასრულდა'),
    ]) {
      await tester.enterText(_quantity, quantity);
      await tester.pump();
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }

    expect(server.log, [
      'PUT lines 10',
      'POST submit',
      'PUT lines 9',
      'POST collect',
      'PUT lines 8',
      'POST receive',
    ]);
    expect(find.text('მიღებული'), findsOneWidget);
    expect(find.text('სხვაობა -2'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordering: only what the sender has is offered', (tester) async {
    // The receiver has none in both: that is what an order is for.
    await _open(tester, _Server('draft', ordered: 0)..available = 1);
    expect(find.textContaining('Lamp'), findsOneWidget);

    final none = _Server('draft', ordered: 3)..available = 0;

    await tester.pumpWidget(const SizedBox());
    await _open(tester, none);
    expect(find.textContaining('Lamp'), findsNothing);
    expect(
      find.text('გამგზავნს ასეთი პროდუქტი ნაშთში არ აქვს'),
      findsOneWidget,
    );

    // Ordered before the sender ran out: still there to be taken off.
    await tester.tap(find.text('შეკვეთაში · 1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lamp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('ordering: categories, brands and order are combined', () async {
    final api = KomeroApi(_Session())..dio.httpClientAdapter = _Catalog();
    final page = await InventoryRepository(api).transferProducts(
      't1',
      senderId: 'w',
      receiverId: 's',
      filter: const StockListFilter(
        categoryIds: ['c'],
        brandIds: ['b1', 'b2'],
        minQuantity: 1,
        sort: StockListSort.most,
      ),
    );

    // p0 has none at the sender, p3 is in another category.
    expect(page.data.map((p) => p.productId), ['p4', 'p2', 'p1']);
    expect(page.total, 3);
  });

  test('ordering: the server\'s order is kept', () async {
    final repo = InventoryRepository(
      KomeroApi(_Session())..dio.httpClientAdapter = _Catalog(),
    );
    Future<List<String>> ids(List<String> brands) async => [
      for (final p in (await repo.transferProducts(
        't1',
        senderId: 'w',
        receiverId: 's',
        filter: StockListFilter(minQuantity: 1, brandIds: brands),
      )).data)
        p.productId,
    ];

    expect(await ids([]), ['p1', 'p2', 'p3', 'p4']);
    // Two answers become one: least at the receiver first, then by name.
    expect(await ids(['b1', 'b2']), ['p2', 'p4', 'p3', 'p1']);
  });

  testWidgets('more than was sent is refused before it is saved', (
    tester,
  ) async {
    final server = _Server('collected', sent: 9);

    await _open(tester, server);
    await tester.enterText(_quantity, '10');
    await tester.pump(const Duration(seconds: 1));

    expect(server.log, isEmpty);
    expect(find.text('გამოგზავნილზე მეტი ვერ მივა'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.tap(find.textContaining('სრულად'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.arrived, 9);
  });

  testWidgets('the button stays above the keyboard on a small phone', (
    tester,
  ) async {
    await _open(tester, _Server('submitted'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 560);
    await tester.pumpAndSettle();

    final button = tester.getRect(find.byType(FilledButton));

    expect(button.bottom, lessThanOrEqualTo(640 - 280));
    expect(tester.getRect(_quantity).bottom, lessThanOrEqualTo(button.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing asks before empty fields become zero', (tester) async {
    final server = _Server('submitted');

    await _open(tester, server);
    await tester.tap(find.text('შეგროვება დასრულდა'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(server.log, isEmpty);

    await tester.tap(find.text('გაუქმება'));
    await tester.pumpAndSettle();
    expect(server.status, 'submitted');
    expect(server.log, isEmpty);
  });

  testWidgets('without enough stock nothing moves and it says why', (
    tester,
  ) async {
    final server = _Server('submitted', sent: 9)..available = 3;

    await _open(tester, server);
    await tester.tap(find.text('შეგროვება დასრულდა'));
    await tester.pumpAndSettle();

    expect(server.status, 'submitted');
    expect(find.textContaining('გამგზავნს არ აქვს'), findsOneWidget);
  });

  testWidgets('offline: a number is parked, and a step is not finished', (
    tester,
  ) async {
    final server = _Server('submitted');

    await _open(tester, server);
    server.offline = true;
    await tester.enterText(_quantity, '4');
    await tester.pump(const Duration(seconds: 1));
    await _settleQueue(tester);
    expect(OfflineQueue.pending.value, hasLength(1));

    await tester.tap(find.text('შეგროვება დასრულდა'));
    await _settleQueue(tester);
    expect(server.status, 'submitted');
    expect(
      OfflineQueue.pending.value.map((w) => w.path.split('/').last),
      ['lines'],
      reason: 'the step itself is never queued',
    );

    server.offline = false;
    await tester.tap(find.text('შეგროვება დასრულდა'));
    await _settleQueue(tester);
    expect(server.log, ['PUT lines 4', 'POST collect']);
    expect(server.sent, 4);
  });

  testWidgets('another phone finished the step: the late save reloads', (
    tester,
  ) async {
    final server = _Server('submitted');

    await _open(tester, server);
    server
      ..sent = 7
      ..status = 'collected';

    await tester.enterText(_quantity, '3');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(server.sent, 7);
    expect(server.arrived, isNull);
    expect(find.textContaining('ეს ეტაპი უკვე დასრულებულია'), findsOneWidget);
    expect(find.text('შეგროვებული'), findsOneWidget);
  });

  testWidgets('a parked save refused later stops the finish', (tester) async {
    final server = _Server('submitted');

    await _open(tester, server);
    server.offline = true;
    await tester.enterText(_quantity, '4');
    await tester.pump(const Duration(seconds: 1));
    await _settleQueue(tester);

    server
      ..offline = false
      ..sent = 7
      ..status = 'collected';
    await tester.tap(find.text('შეგროვება დასრულდა'));
    await _settleQueue(tester);

    expect(server.log, ['PUT lines 4'], reason: 'collected is not finished');
    expect(server.status, 'collected');
    expect(find.text('შეგროვებული'), findsOneWidget);
  });

  testWidgets('each branch works only on its own step', (tester) async {
    await _open(tester, _Server('submitted'), own: ['s']);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TextField), findsOneWidget, reason: 'only the search');

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _Server('collected', sent: 1), own: ['w']);
    expect(find.byType(FilledButton), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _Server('draft'), own: ['w']);
    expect(find.byType(FilledButton), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _Server('submitted'), permissions: ['inventory.view']);
    expect(find.byType(FilledButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('correcting', () {
    Future<void> edit(WidgetTester tester) async {
      await tester.tap(find.text('რედაქტირება'));
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.text('შენახვა'));
      await tester.pumpAndSettle();
    }

    testWidgets('the receiver corrects a sent order, saved by the button', (
      tester,
    ) async {
      final server = _Server('submitted');

      await _open(tester, server, own: ['s']);
      await edit(tester);
      expect(find.text('შეცვლილია: 0'), findsOneWidget);
      // Every product, to add more, not only what is in the order.
      expect(find.text('მიმღების ნაშთი'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      await tester.enterText(_quantity, '12');
      await tester.pump(const Duration(seconds: 2));
      expect(server.log, isEmpty, reason: 'nothing saves by itself');
      expect(find.text('შეცვლილია: 1'), findsOneWidget);

      await save(tester);
      expect(server.log, ['PUT stage 12']);
      expect(server.status, 'submitted');
      expect(find.text('ცვლილებები შეინახა'), findsOneWidget);
      expect(find.text('რედაქტირება'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an order cannot be emptied, and leaving asks first', (
      tester,
    ) async {
      final server = _Server('submitted');

      await _open(tester, server, own: ['s']);
      await edit(tester);
      await tester.enterText(_quantity, '');
      await tester.pumpAndSettle();
      expect(find.text('შეცვლილია: 1'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      await tester.tap(find.text('გაუქმება'));
      await tester.pumpAndSettle();
      expect(find.text('გსურთ შენახვის გარეშე გასვლა?'), findsOneWidget);
      await tester.tap(find.text('გასვლა'));
      await tester.pumpAndSettle();

      expect(server.log, isEmpty);
      expect(find.text('რედაქტირება'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('the sender corrects what was collected, up to its stock', (
      tester,
    ) async {
      final server = _Server('collected', sent: 9)..available = 3;

      await _open(tester, server, own: ['w']);
      await edit(tester);
      expect(find.text('12'), findsOneWidget, reason: '3 left and 9 on the way');
      expect(find.byIcon(LucideIcons.scan_barcode), findsNothing);

      await tester.enterText(_quantity, '13');
      await tester.pumpAndSettle();
      await save(tester);
      expect(server.sent, 9);
      expect(find.text('შეცვლილია: 1'), findsOneWidget);
      expect(find.text('13'), findsOneWidget, reason: 'what was typed stays');

      await tester.enterText(_quantity, '7');
      await tester.pumpAndSettle();
      await save(tester);
      expect((server.sent, server.available), (7, 5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('without a signal it is not saved and not parked', (
      tester,
    ) async {
      final server = _Server('submitted');

      await _open(tester, server, own: ['s']);
      await edit(tester);
      await tester.enterText(_quantity, '12');
      server.offline = true;
      await tester.pumpAndSettle();
      await save(tester);

      expect(OfflineQueue.pending.value, isEmpty);
      expect(
        find.text('საჭიროა ინტერნეტ კავშირი. ცვლილებები ჯერ არ შენახულა.'),
        findsOneWidget,
      );
      expect(find.text('შეცვლილია: 1'), findsOneWidget);
    });

    testWidgets('numbers corrected meanwhile stop the finish and the edit', (
      tester,
    ) async {
      const changed = 'გადაადგილება შეიცვალა. გადაამოწმეთ ახალი რაოდენობები.';
      final server = _Server('submitted', sent: 5);

      // Works at both ends: both buttons are there.
      await _open(tester, server);
      expect(find.text('რედაქტირება'), findsOneWidget);

      server
        ..ordered = 6
        ..version = 2;
      await tester.tap(find.text('შეგროვება დასრულდა'));
      await _settleQueue(tester);
      expect(server.status, 'submitted');
      expect(find.text(changed), findsOneWidget);
      expect(find.text('6'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('რედაქტირება'));
      await tester.pumpAndSettle();
      await tester.enterText(_quantity, '8');
      server.version = 3;
      await tester.pumpAndSettle();
      await save(tester);
      await _settleQueue(tester);
      expect(server.ordered, 6);
      expect(find.text('შეცვლილია: 1'), findsNothing);
      expect(find.text(changed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a product taken out of the order takes its number along', (
      tester,
    ) async {
      final server = _Server('submitted');

      await _open(tester, server, own: ['w']);
      server.ordered = 0;
      await tester.enterText(_quantity, '4');
      await tester.pump(const Duration(seconds: 1));
      await _settleQueue(tester);

      expect(server.log, ['PUT lines 4'], reason: 'not again and again');
      expect(find.byType(EntityThumb), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('receiving: what is left and what does not add up', (
    tester,
  ) async {
    Finder row() => find.byType(EntityThumb);

    await _open(tester, _Server('collected', sent: 8));
    expect(find.text('სხვაობები'), findsOneWidget);
    await tester.tap(find.text('დარჩენილი · 1'));
    await tester.pumpAndSettle();
    expect(row(), findsOneWidget);

    // Typed short of what was sent: the row stays put under the thumb.
    await tester.enterText(_quantity, '6');
    await tester.pumpAndSettle();
    expect(row(), findsOneWidget);
    expect(find.text('სხვაობა -2'), findsOneWidget);

    await tester.tap(find.text('ყველა'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('დარჩენილი'));
    await tester.pumpAndSettle();
    expect(row(), findsNothing);

    await tester.tap(find.text('სხვაობები · 1'));
    await tester.pumpAndSettle();
    expect(row(), findsOneWidget);

    // Counted again and it was all there.
    await tester.enterText(_quantity, '8');
    await tester.pumpAndSettle();
    expect(find.text('სხვაობები'), findsOneWidget);
    // Let the save go out.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list is filtered by status', (tester) async {
    await _open(tester, _Server('draft'), home: const TransfersScreen());

    Future<void> pick(String from, String to) async {
      await tester.tap(find.text(from));
      await tester.pumpAndSettle();
      await tester.tap(find.text(to).last);
      await tester.pumpAndSettle();
    }

    await pick('ყველა სტატუსი', 'შეგროვებული');
    expect(find.text('Shop'), findsNothing);

    await pick('შეგროვებული', 'მზადდება');
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('1 გადატანა'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finished step closes; the next is opened from the list', (
    tester,
  ) async {
    final server = _Server('draft');

    await _open(tester, server, home: const TransfersScreen());
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('საწყობში გაგზავნა'));
    await tester.pumpAndSettle();

    expect(server.log, ['POST submit']);
    expect(find.byType(TransferDetailScreen), findsNothing);

    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    expect(find.text('შეგროვება დასრულდა'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a number typed just before leaving is saved', (tester) async {
    final server = _Server('submitted');

    await _open(tester, server, home: const TransfersScreen());
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    await tester.enterText(_quantity, '6');
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(TransferDetailScreen), findsNothing);
    expect(server.sent, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new order: from any branch, to one of my own', (tester) async {
    await _open(
      tester,
      _Server('draft'),
      own: ['s'],
      home: const TransferScreen(),
    );

    // The only branch of theirs is already picked.
    expect(find.text('Branch s'), findsOneWidget);
    await tester.tap(find.text('საიდან'));
    await tester.pumpAndSettle();
    expect(find.text('Branch w'), findsOneWidget);
    expect(find.text('Branch x'), findsOneWidget);
  });
}
