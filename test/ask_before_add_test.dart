import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/features/inventory/count_detail_screen.dart';
import 'package:komero_mobile/src/features/inventory/count_scan_screen.dart';
import 'package:komero_mobile/src/features/inventory/scan_pane.dart';
import 'package:komero_mobile/src/features/inventory/transfer_scan_screen.dart';
import 'package:komero_mobile/src/models/inventory.dart';

const _plate = {
  'productId': 'p2',
  'name': 'White plate',
  'sku': 'PL-01',
  'barcode': null,
  'image': null,
  'categoryName': 'Plates',
  'quantity': 0,
};

/// A count and a transfer that hold a cup and, once added, a plate.
class _Api extends KomeroApi {
  _Api() : super(SessionController());

  /// p2 joined, with this number against it.
  bool joined = false;
  int? counted;

  /// The signal goes after this many more scans.
  int? scansLeft;

  /// Off while receiving: the refusal then says nothing about the product.
  bool offers = true;
  final sent = <Object?>[];
  final parked = <Object?>[];
  final searches = <Object?>[];

  Map<String, dynamic> _line(String id, String name, int? counted) => {
    'productId': id,
    'name': name,
    'expected': 0,
    'current': 0,
    'reserved': 0,
    'moved': false,
    'counted': counted,
  };

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    if (path.endsWith('/outside')) {
      searches.add(query!['search']);

      return [if (!joined) _plate] as T;
    }

    if (path.startsWith('Product/barcode/')) {
      return {'productId': 'p2', 'name': 'White plate', 'sku': 'PL-01'} as T;
    }

    if (path.contains('stock-counts/')) {
      return {
            'count': {
              'id': 'c1',
              'locationId': 'l1',
              'status': 'draft',
              'createdAt': '2026-12-28T08:00:00Z',
            },
            'lines': [
              _line('p1', 'Cup', null),
              if (joined) _line('p2', 'White plate', counted),
            ],
          }
          as T;
    }

    return <dynamic>[] as T;
  }

  @override
  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    // Thumbnails of products without a web image; not a scan.
    if (path.startsWith('product-stock-photos')) return <String, dynamic>{} as T;

    if (scansLeft == 0) throw ApiException(0, 'no signal');
    if (scansLeft != null) scansLeft = scansLeft! - 1;

    sent.add(body);

    final scan = body! as Map;
    final transfer = path.contains('transfer');
    final details = {
      if (offers) 'product': _plate,
    };

    if (!joined && transfer && scan['addNew'] != true) {
      throw ApiException(
        404,
        'not in it',
        errorCode: 'product_not_in_transfer',
        details: details,
      );
    }
    if (!joined && scan['onlyListed'] == true) {
      throw ApiException(
        409,
        'not in it',
        errorCode: 'product_not_in_count',
        details: details,
      );
    }

    joined = true;
    counted = (counted ?? 0) + ((scan['quantity'] ?? 1) as int);

    return (transfer
            ? {'productId': 'p2', 'quantity': counted}
            : {
                'line': _line('p2', 'White plate', counted),
                'added': scan['quantity'],
              })
        as T;
  }

  @override
  Future<void> park(
    String method,
    String path, {
    required String label,
    Object? body,
    Map<String, dynamic>? query,
  }) async => parked.add(body);

  @override
  Future<void> queuedWrite(
    String method,
    String path, {
    required String label,
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    if (scansLeft == 0) {
      parked.add(body);
      throw WriteQueued();
    }

    sent.add(body);
    joined = true;
  }

  @override
  Future<bool> drain(String prefix) async => scansLeft != 0;

  @override
  Future<Object?> readCached(
    String path, {
    Map<String, dynamic>? query,
  }) async => null;
}

class _Camera extends MobileScannerPlatform {
  int stops = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() => const SizedBox();
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async =>
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.off,
        size: Size(100, 100),
      );
  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> dispose() async {}
}

Future<void> _open(WidgetTester tester, _Api api, Widget home) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: komeroLightTheme,
        locale: const Locale('en'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// The scanner spins while a question is up, so nothing ever settles.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _scan(WidgetTester tester, String code) async {
  tester
      .widget<ScanPane>(find.byType(ScanPane))
      .onDetect(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await _settle(tester);
}

void main() {
  const countQuestion = 'This product is not in this count. Add it?';
  const transferQuestion = 'This product is not in the order. Add it?';
  late _Camera camera;

  setUp(() => MobileScannerPlatform.instance = camera = _Camera());

  test('a joining line says nothing about a number', () {
    expect(StockCountLineInput(productId: 'p1', join: true).toJson(), {
      'productId': 'p1',
      'join': true,
    });
  });

  testWidgets('count scan: no changes nothing, yes counts it once', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api, const CountScanScreen(countId: 'c1'));

    await _scan(tester, '486');
    await tester.enterText(find.byType(TextField), '3');
    await _tap(tester, 'Add');
    expect(find.textContaining(countQuestion), findsOneWidget);
    await _tap(tester, 'Cancel');
    expect(api.sent, [
      {'code': 'PL-01', 'quantity': 3, 'onlyListed': true},
    ]);
    expect(api.joined, isFalse);

    await _scan(tester, '486');
    await tester.enterText(find.byType(TextField), '3');
    await _tap(tester, 'Add');
    await _tap(tester, 'Add to count');
    expect(api.sent.last, {'code': 'PL-01', 'quantity': 3});
    expect(api.counted, 3);

    await _scan(tester, '486');
    await _tap(tester, 'Add');
    expect(find.textContaining(countQuestion), findsNothing);
    expect(api.counted, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('count scan: a signal lost after yes parks a plain scan', (
    tester,
  ) async {
    final api = _Api()..scansLeft = 1;
    await _open(tester, api, const CountScanScreen(countId: 'c1'));

    await _scan(tester, '486');
    await _tap(tester, 'Add');
    await _tap(tester, 'Add to count');

    expect(api.parked, [
      {'code': 'PL-01', 'quantity': 1},
    ]);
  });

  testWidgets('count search: joins uncounted and keeps typed numbers', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api, const CountDetailScreen(countId: 'c1'));

    // Typed, not saved.
    await tester.tap(find.byIcon(LucideIcons.plus));
    await _settle(tester);

    await tester.enterText(find.byType(TextField), 'p');
    await _settle(tester);
    expect(api.searches, isEmpty);

    await tester.enterText(find.byType(TextField), 'plate');
    await _settle(tester);
    expect(api.searches, ['plate']);
    expect(find.text('Not in this count'), findsOneWidget);

    await _tap(tester, 'White plate');
    expect(find.textContaining(countQuestion), findsOneWidget);
    await _tap(tester, 'Add to count');
    expect(api.sent, [
      {
        'lines': [
          {'productId': 'p2', 'join': true},
        ],
      },
    ]);

    // Its number is asked for next; closed, it stays uncounted.
    await _tap(tester, 'Cancel');
    expect(find.text('White plate'), findsOneWidget);
    expect(find.text('Not in this count'), findsNothing);
    expect(find.text('Cup'), findsOneWidget, reason: 'the search is cleared');
    expect(find.text('1'), findsOneWidget, reason: 'typed before the search');
    expect(find.text('—'), findsOneWidget, reason: 'not counted, not 0');
    expect(tester.takeException(), isNull);
  });

  Widget transfer(TransferStatus step) =>
      TransferScanScreen(transferId: 't1', step: step, names: const {});

  testWidgets('collecting: asks with the camera off, then adds', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api, transfer(TransferStatus.submitted));

    await _scan(tester, '486');
    expect(find.textContaining(transferQuestion), findsOneWidget);
    expect(camera.stops, 1);
    await _tap(tester, 'Add to transfer');

    expect(api.sent, [
      {'status': 'submitted', 'code': '486'},
      {'status': 'submitted', 'code': '486', 'addNew': true},
    ]);
    expect(find.text('White plate'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collecting: a signal lost after yes parks the yes too', (
    tester,
  ) async {
    final api = _Api()..scansLeft = 1;
    await _open(tester, api, transfer(TransferStatus.submitted));

    await _scan(tester, '486');
    await _tap(tester, 'Add to transfer');

    expect(api.parked, [
      {'status': 'submitted', 'code': '486', 'addNew': true},
    ]);
  });

  testWidgets('receiving: refused, never asked', (tester) async {
    final api = _Api()..offers = false;
    await _open(tester, api, transfer(TransferStatus.collected));

    await _scan(tester, '486');

    expect(find.textContaining(transferQuestion), findsNothing);
    expect(find.textContaining('486: '), findsOneWidget);
    expect(api.sent, hasLength(1));
  });
}
