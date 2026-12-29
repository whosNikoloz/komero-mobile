import 'dart:async';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:komero_mobile/l10n/app_localizations.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/core/theme/app_theme.dart';
import 'package:komero_mobile/src/data/repositories.dart';
import 'package:komero_mobile/src/features/dashboard/dashboard_screen.dart'
    show meProvider;
import 'package:komero_mobile/src/features/inventory/count_scan_screen.dart';
import 'package:komero_mobile/src/features/inventory/product_search_field.dart';
import 'package:komero_mobile/src/features/inventory/scanner_screen.dart';
import 'package:komero_mobile/src/features/inventory/transfer_scan_screen.dart';
import 'package:komero_mobile/src/models/inventory.dart';
import 'package:komero_mobile/src/models/me.dart';
import 'package:komero_mobile/src/models/recognition.dart';

/// Who holds the phone's one camera, in order.
final _log = <String>[];

class _Scanner extends MobileScannerPlatform {
  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() => const SizedBox();
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    _log.add('scanner on');

    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(100, 100),
    );
  }

  @override
  Future<void> stop() async => _log.add('scanner off');
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> dispose() async {}
}

class _Camera extends CameraPlatform {
  final frames = StreamController<CameraImageData>.broadcast();

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];
  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async => 1;
  @override
  Future<int> createCamera(
    CameraDescription cameraDescription,
    ResolutionPreset? resolutionPreset, {
    bool enableAudio = false,
  }) async => 1;
  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async => _log.add('camera on');
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        const CameraInitializedEvent(
          1,
          1920,
          1080,
          ExposureMode.auto,
          true,
          FocusMode.auto,
          true,
        ),
      );
  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      StreamController<CameraErrorEvent>().stream;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();
  @override
  Future<void> lockCaptureOrientation(
    int cameraId,
    DeviceOrientation orientation,
  ) async {}
  @override
  bool supportsImageStreaming() => true;
  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) => frames.stream;
  @override
  Widget buildPreview(int cameraId) => const SizedBox.expand();
  @override
  Future<void> dispose(int cameraId) async => _log.add('camera off');
}

class _Recognition extends RecognitionRepository {
  _Recognition() : super(KomeroApi(SessionController()));

  bool on = true;

  RecognizedItem answer = RecognizedItem.fromJson({'status': 'unknown'});

  @override
  Future<bool> ready() async => on;
  @override
  Future<List<RecognizedItem>> recognize(
    Uint8List jpeg, {
    required bool several,
  }) async => [answer];
}

/// Answers every list with nothing, and keeps what is uploaded.
class _Api extends KomeroApi {
  _Api() : super(SessionController());

  final posts = <String>[];
  final bodies = <Object?>[];

  /// No disk in a test.
  @override
  Future<Object?> readCached(
    String path, {
    Map<String, dynamic>? query,
  }) async => null;

  @override
  Stream<T> cached<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) => get<T>(path).asStream();

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async =>
      (path.contains('stock-locations/products/')
              ? <dynamic>[
                  for (final (name, n) in [('Vake', 5), ('Gldani', 7)])
                    {
                      'locationId': name,
                      'locationName': name,
                      'hasRow': true,
                      'quantity': n,
                      'availableQuantity': n,
                    },
                ]
              : <dynamic>[])
          as T;

  @override
  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    posts.add(path);
    bodies.add(body);

    if (path.contains('transfer')) {
      return {'productId': 'a', 'quantity': 4} as T;
    }
    if (path.endsWith('/scan')) {
      return {
            'line': {'productId': 'a', 'name': 'Drill', 'counted': 5},
            'added': 5,
          }
          as T;
    }

    return <dynamic>[] as T;
  }
}

void main() {
  late _Api api;
  late _Camera camera;
  late _Recognition recognition;

  setUp(() {
    _log.clear();
    MobileScannerPlatform.instance = _Scanner();
    CameraPlatform.instance = camera = _Camera();
    recognition = _Recognition();
    api = _Api();
    SharedPreferences.setMockInitialValues({'komero_camera_tips_seen': true});
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      // Cancelling the frame stream answers outside the test's own clock.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    bool ready = true,
    Widget home = const ScannerScreen(),
  }) async {
    recognition.on = ready;

    // A small phone: 360 x 640.
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          meProvider.overrideWith(
            (ref) => Stream.value(
              Me.fromJson(const {
                'userId': 'u1',
                'tenant': {'tenantId': 't1', 'role': 'Owner'},
              }),
            ),
          ),
          recognitionRepositoryProvider.overrideWithValue(recognition),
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
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  /// The button on the sheet a named product comes up on.
  Future<void> act(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pump();
    await tap(tester, label);
  }

  /// One camera frame, through the real conversion and its isolate.
  Future<void> frame(WidgetTester tester) async {
    await tester.runAsync(() async {
      camera.frames.add(
        CameraImageData(
          format: const CameraImageFormat(ImageFormatGroup.bgra8888, raw: 0),
          width: 32,
          height: 18,
          planes: [
            CameraImagePlane(bytes: Uint8List(32 * 18 * 4), bytesPerRow: 128),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await tester.pump();
  }

  testWidgets('a store without it sees the scanner as it was', (tester) async {
    await open(tester, ready: false);
    expect(find.text('კამერა'), findsNothing);
  });

  testWidgets('one owner of the camera at a time, there and back', (
    tester,
  ) async {
    await open(tester);

    for (var i = 0; i < 10; i++) {
      await tap(tester, 'კამერა');
      await tap(tester, 'ბარკოდი');
    }

    expect(_log, [
      'scanner on',
      for (var i = 0; i < 10; i++) ...[
        'scanner off',
        'camera on',
        'camera off',
        'scanner on',
      ],
    ]);
  });

  testWidgets('lets go in the background and on leaving', (tester) async {
    await open(tester);
    await tap(tester, 'კამერა');

    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
    expect(_log.last, 'camera off');

    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
    expect(_log.last, 'camera on');

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    expect(_log, contains('camera off'));
    expect(
      _log.lastIndexOf('camera off'),
      greaterThan(_log.lastIndexOf('camera on')),
    );
  });

  testWidgets('an unknown product offers the barcode', (tester) async {
    await open(tester);
    await tap(tester, 'კამერა');
    await frame(tester);

    expect(find.text('ნაცნობი პროდუქტი არ ჩანს'), findsOneWidget);
    expect(find.text('სახელით ძებნა'), findsOneWidget);

    await tap(tester, 'ბარკოდის სკანირება');
    expect(_log.last, 'scanner on');
  });

  testWidgets('a list to choose from fits a small phone', (tester) async {
    recognition.answer = RecognizedItem.fromJson({
      'status': 'choose',
      'candidates': [
        for (final id in ['a', 'b'])
          {
            'score': 0.5,
            'product': {
              'productId': id,
              'name': 'Drill $id with a rather long name for a small card',
              'sku': 'DR-$id',
              'variant': ['Voltage: 18V'],
            },
          },
      ],
    });
    await open(tester);
    await tap(tester, 'კამერა');
    for (var i = 0; i < 3; i++) {
      await frame(tester);
    }

    expect(find.text('რომელია?'), findsOneWidget);
    expect(find.textContaining('DR-a'), findsOneWidget);
    expect(_log.last, 'camera on');

    // Picking one lets go of the camera and shows the product.
    await tester.tap(find.textContaining('DR-a'));
    await settle(tester);
    expect(find.text('ნაშთები'), findsOneWidget);
    expect(_log.last, 'camera off');

    // Closing it offers to teach the camera this side; only a yes uploads.
    await tester.tapAt(const Offset(180, 5));
    await settle(tester);
    expect(_log.last, 'camera off');
    expect(api.posts, isEmpty);
    await tap(tester, 'ამ ხედის შენახვა');
    expect(api.posts, ['product-stock-photos/a']);
    expect(_log.last, 'camera on');
  });

  /// The camera names product A, on two pictures that agree.
  Future<void> seeDrill(WidgetTester tester) async {
    recognition.answer = RecognizedItem.fromJson({
      'status': 'match',
      'candidates': [
        {
          'score': 0.9,
          'product': {'productId': 'a', 'name': 'Drill', 'sku': 'DR-1'},
        },
      ],
    });
    await tap(tester, 'კამერა');
    await frame(tester);
    await frame(tester);
    await settle(tester);
  }

  testWidgets('looking up: a card with price and stock, and on to the next', (
    tester,
  ) async {
    await open(tester);
    await seeDrill(tester);

    expect(find.text('Drill'), findsOneWidget);
    expect(find.text('სულ 12'), findsOneWidget);
    expect(find.text('Gldani 7  ·  Vake 5'), findsOneWidget);
    expect(find.text('ნაშთები'), findsNothing);
    expect(_log.last, 'camera on');

    // Nothing in view for a moment: the card stays to be read.
    recognition.answer = RecognizedItem.fromJson({'status': 'unknown'});
    await frame(tester);
    expect(find.text('Drill'), findsOneWidget);

    recognition.answer = RecognizedItem.fromJson({
      'status': 'match',
      'candidates': [
        {
          'score': 0.9,
          'product': {'productId': 'b', 'name': 'Saw', 'sku': 'SW-1'},
        },
      ],
    });
    await frame(tester);
    await frame(tester);
    await settle(tester);
    expect(find.text('Saw'), findsOneWidget);
    expect(find.text('Drill'), findsNothing);
    expect(_log.where((e) => e == 'camera on'), hasLength(1));

    // A tap has the whole sheet, and closing it looks again.
    await tap(tester, 'Saw');
    expect(find.text('ნაშთები'), findsOneWidget);
    expect(_log.last, 'camera off');
    await tester.tapAt(const Offset(180, 5));
    await settle(tester);
    expect(_log.last, 'camera on');

    // Unknown for longer: the other ways to find it are back.
    recognition.answer = RecognizedItem.fromJson({'status': 'unknown'});
    for (var i = 0; i < 3; i++) {
      await frame(tester);
    }
    expect(find.text('ბარკოდის სკანირება'), findsWidgets);
    expect(api.posts, isEmpty);
  });

  testWidgets('a search box is filled with what the camera sees', (
    tester,
  ) async {
    var searched = '';
    await open(
      tester,
      home: Scaffold(body: ProductSearchField(onChanged: (v) => searched = v)),
    );
    await tester.tap(find.byIcon(LucideIcons.camera));
    await settle(tester);
    await seeDrill(tester);

    // The sheet first, with the camera still on; the button picks it.
    expect(searched, '');
    expect(_log.last, 'camera on');
    await act(tester, 'არჩევა');

    expect(searched, 'DR-1');
    expect(find.byType(ProductSearchField), findsOneWidget);
    expect(_log.last, 'camera off');
  });

  testWidgets('counting: asks how many, and stays for the next one', (
    tester,
  ) async {
    await open(tester, home: const CountScanScreen(countId: 'c1'));
    await seeDrill(tester);

    expect(api.posts, isEmpty);
    await act(tester, 'დათვლა');
    await tester.enterText(find.byType(TextField), '5');
    await tap(tester, 'დამატება');
    expect(api.bodies.single, {
      'code': 'DR-1',
      'quantity': 5,
      'onlyListed': true,
    });
    expect(find.text('Drill: 5'), findsWidgets);
    expect(_log.last, 'camera on');

    await tap(tester, 'ბარკოდი');
    expect(_log.last, 'scanner on');
  });

  testWidgets('a transfer gets nothing from the camera without a yes', (
    tester,
  ) async {
    await open(
      tester,
      home: const TransferScanScreen(
        transferId: 't1',
        step: TransferStatus.submitted,
        names: {},
      ),
    );
    await seeDrill(tester);
    expect(api.posts, isEmpty);

    await act(tester, 'დამატება');
    // On the question, and on the sheet under it.
    expect(find.text('DR-1'), findsWidgets);
    expect(api.posts, isEmpty);

    await tap(tester, 'დამატება');
    expect(api.bodies.single, {'status': 'submitted', 'code': 'DR-1'});
    expect(find.text('Drill: 4'), findsWidgets);
    expect(_log.last, 'camera on');
    expect(_log.where((e) => e == 'scanner on'), hasLength(1));
  });
}
