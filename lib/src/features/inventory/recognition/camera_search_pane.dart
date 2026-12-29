import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/net/api_client.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/repositories.dart';
import '../../../l10n_ext.dart';
import '../../../models/inventory.dart';
import '../../../models/perm.dart';
import '../../../models/recognition.dart';
import '../../../widgets/common.dart';
import '../../../widgets/sheet.dart';
import '../../dashboard/dashboard_screen.dart' show meProvider;
import 'camera_picture.dart';
import 'product_tile.dart';
import 'recognition_loop.dart';
import 'recognition_steadier.dart';

/// Whether to offer the camera at all: the operator may look products up, and
/// the store has the service on. Any failure is a no — the barcode is always
/// there.
final cameraSearchReadyProvider = FutureProvider.autoDispose<bool>((ref) async {
  try {
    final me = await ref.watch(meProvider.future);

    // The same ones that allow a barcode lookup.
    if (![
      Perm.inventoryView,
      Perm.productsView,
      Perm.inventoryCount,
      Perm.inventoryTransfer,
    ].any(me.can)) {
      return false;
    }

    return await ref.watch(recognitionRepositoryProvider).ready();
  } catch (_) {
    return false;
  }
});

/// The live camera that names products, for the scanner's Camera mode.
///
/// Holds the phone's camera only while it is on screen and looking: the
/// barcode scanner, the product sheet and its photo button each need it for
/// themselves, and two users of it at once break both.
///
/// Theme exception, as in the scanner: what is drawn straight on the camera
/// feed is fixed black and white. The panel under it is themed.
class CameraSearchPane extends ConsumerStatefulWidget {
  const CameraSearchPane({
    super.key,
    required this.several,
    required this.onOpen,
    required this.onBarcode,
    required this.onSearch,
    required this.onClosed,
    this.live = false,
  });

  /// Everything in view, rather than the one product in the square.
  final bool several;

  /// A named product is shown on a card, with its price and stock, and the
  /// camera goes on to the next one. Otherwise it is opened.
  final bool live;

  /// Shows the product. `unnamed` is the last picture, when the camera did not
  /// name the product by itself.
  final Future<void> Function(BarcodeLookup product, {Uint8List? unnamed})
  onOpen;
  final void Function(Uint8List? unnamed) onBarcode;
  final Future<void> Function(Uint8List? unnamed) onSearch;

  /// The server will not answer this operator, or this store.
  final void Function(ApiException reason) onClosed;

  @override
  ConsumerState<CameraSearchPane> createState() => CameraSearchPaneState();
}

class CameraSearchPaneState extends ConsumerState<CameraSearchPane>
    with WidgetsBindingObserver {
  late final RecognitionLoop _loop;

  CameraController? _camera;

  /// Opening and closing take turns: a quick there-and-back must not leave two
  /// cameras open, or none.
  Future<void> _turn = Future.value();
  bool _wanted = false;

  /// Something else is on top; coming back to the app does not start it.
  bool _covered = false;
  bool _tired = false;
  bool _torch = false;
  String? _cameraError;
  String? _problem;
  bool _barcodeInstead = false;

  /// No signal is a fact about the place, not a fault: not painted as one.
  bool _problemIsFault = false;
  int _unreadable = 0;

  ScanState _state = ScanState.checking;
  List<Candidate> _list = const [];
  List<({RecognizedItem item, bool sure})> _items = const [];

  /// Live: the last product named. It stays while the phone moves on, until
  /// the next one or until nothing known is in view for a moment.
  BarcodeLookup? _named;
  int _misses = 0;

  /// [_named] by branch; null until it is known.
  List<ProductLocationStock>? _branches;
  StreamSubscription<List<ProductLocationStock>>? _stock;

  @override
  void initState() {
    super.initState();
    _loop = RecognitionLoop(
      send: ref.read(recognitionRepositoryProvider).recognize,
      onOne: _onOne,
      onSeveral: _onSeveral,
      onProblem: _onProblem,
      onTired: _onTired,
      live: widget.live,
    );
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _open();
  }

  @override
  void didUpdateWidget(CameraSearchPane oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.several == widget.several) return;

    _clear();

    if (_camera != null) {
      _loop.start(several: widget.several);
    } else if (!_covered) {
      _open();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not on `inactive`: the camera permission question itself causes that.
    if (state == AppLifecycleState.hidden) {
      release();
    } else if (state == AppLifecycleState.resumed && !_covered && !_tired) {
      _open();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(const []);
    _stock?.cancel();
    _letGo();
    super.dispose();
  }

  void _clear() {
    _state = ScanState.checking;
    _list = const [];
    _items = const [];
    _forget();
    _problem = null;
    _barcodeInstead = false;
    _cameraError = null;
    _tired = false;
    _unreadable = 0;
  }

  void _forget() {
    _stock?.cancel();
    _named = null;
    _branches = null;
    _misses = 0;
  }

  void _name(BarcodeLookup product) {
    if (product.productId == _named?.productId) {
      _misses = 0;

      return;
    }

    _forget();
    _named = product;
    HapticFeedback.vibrate();
    _stock = ref
        .read(locationRepositoryProvider)
        .forProductLive(product.productId)
        .listen(
          (rows) {
            if (mounted) setState(() => _branches = rows);
          },
          // The total that came with the product still stands.
          onError: (Object _) {},
        );
  }

  Future<void> _inTurn(Future<void> Function() step) =>
      _turn = _turn.then((_) => step()).catchError((Object e) {
        debugPrint('camera search: $e');
      });

  Future<void> _open() {
    _wanted = true;

    return _inTurn(() async {
      if (!mounted || !_wanted || _camera != null) return;

      setState(_clear);

      CameraController? camera;

      try {
        final all = await availableCameras();

        camera = CameraController(
          all.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.back,
            orElse: () => all.first,
          ),
          // 1080p; anything lower gives a square below 900 px.
          ResolutionPreset.veryHigh,
          enableAudio: false,
          imageFormatGroup: kFrameFormat,
        );
        await camera.initialize();
        await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);

        if (mounted && _wanted) await camera.startImageStream(_onFrame);
      } catch (e) {
        if (mounted) {
          final refused =
              e is CameraException && e.code.startsWith('CameraAccess');

          setState(
            () => _cameraError = refused
                ? context.l.cameraPermissionNeeded
                : context.l.somethingWentWrong,
          );
        }

        await camera?.dispose();

        return;
      }

      // Left, or covered, while it was starting.
      if (!mounted || !_wanted) {
        await camera.dispose();

        return;
      }

      setState(() {
        _camera = camera;
        _torch = false;
      });
      _loop.start(several: widget.several);
    });
  }

  /// Stops looking and gives the phone's camera back. Done when it is free.
  Future<void> release() {
    final done = _letGo();

    if (mounted) setState(() {});

    return done;
  }

  Future<void> _letGo() {
    _wanted = false;
    _loop.stop();

    return _inTurn(() async {
      final camera = _camera;

      if (camera == null) return;

      _camera = null;

      // The preview has to be off the screen before what it draws goes away.
      if (mounted) {
        setState(() {});
        await WidgetsBinding.instance.endOfFrame.timeout(
          const Duration(milliseconds: 100),
          onTimeout: () {},
        );
      }

      try {
        await camera.stopImageStream();
      } finally {
        await camera.dispose();
      }
    });
  }

  Future<void> toggleTorch() async {
    final camera = _camera;

    if (camera == null) return;

    try {
      await camera.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      _torch = !_torch;
    } on CameraException {
      // No light on this phone.
    }
  }

  void _onFrame(CameraImage image) {
    final camera = _camera;

    if (camera == null) return;

    _loop.onFrame(
      (several) => toJpeg(
        frameData(image, camera.description.sensorOrientation),
        square: !several,
      ),
    );
  }

  void _onOne(ScanState state, List<Candidate> list) {
    if (!mounted) return;

    _answered();
    setState(() {
      _state = state;
      _list = list;

      if (!widget.live) return;

      switch (state) {
        case ScanState.found:
          _name(list.first.product);
        case ScanState.unknown:
          if (++_misses >= 3) _forget();
        // Less sure of the same product is no reason to take its card away.
        case ScanState.probably || ScanState.choose:
          if (list.first.productId != _named?.productId) _forget();
        case ScanState.checking:
      }
    });

    if (state == ScanState.found && !widget.live) {
      HapticFeedback.vibrate();
      _cover(() => widget.onOpen(list.first.product));
    }
  }

  void _onSeveral(List<({RecognizedItem item, bool sure})> items) {
    if (!mounted) return;

    _answered();
    setState(() => _items = items);
  }

  void _answered() {
    _problem = null;
    _barcodeInstead = false;
    _unreadable = 0;
  }

  void _onProblem(ApiException e) {
    if (!mounted) return;

    if (e.status == 401 || e.status == 403) {
      widget.onClosed(e);

      return;
    }

    // Others are scanning too: the loop waits, and nobody needs to know.
    if (e.status == 429 || e.errorCode == 'recognition_busy') return;

    // One broken picture is nothing; three in a row is something.
    if (e.status == 400 && ++_unreadable < 3) return;

    final l = context.l;

    setState(() {
      _barcodeInstead = e.status == 503;
      _problemIsFault = e.status != 0;
      _problem = switch (e.status) {
        0 => l.noConnection,
        503 => l.cameraUnavailable,
        _ => l.somethingWentWrong,
      };
    });
  }

  void _onTired() {
    if (!mounted) return;

    setState(() => _tired = true);
    release();
  }

  /// Runs [show] with the camera let go, and looks again after it.
  Future<void> _cover(Future<void> Function() show) async {
    if (_covered) return;

    _covered = true;
    await release();

    if (!mounted) return;

    try {
      await show();
    } finally {
      _covered = false;
    }

    // Not while what [show] answered is closing this screen.
    if (mounted && (ModalRoute.of(context)?.isActive ?? true)) await _open();
  }

  void _pick(Candidate c) {
    // Named by the camera a moment ago: there is nothing to teach it.
    final known = c.productId == _loop.opened;

    _loop.opened = c.productId;
    _cover(
      () => widget.onOpen(c.product, unnamed: known ? null : _loop.lastPicture),
    );
  }

  /// A tap on something in "several products": the product, or the list when
  /// it is only a maybe.
  void _pickItem(({RecognizedItem item, bool sure}) shown) => _cover(() async {
    final product = shown.sure
        ? shown.item.candidates.first.product
        : await showKomeroSheet<BarcodeLookup>(
            context,
            title: context.l.cameraChoose,
            builder: (sheet) => Column(
              children: [
                for (final c in shown.item.candidates)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ProductTile(
                      product: c.product,
                      onTap: () => Navigator.pop(sheet, c.product),
                    ),
                  ),
              ],
            ),
          );

    if (product != null && mounted) await widget.onOpen(product);
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final camera = _camera;

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (camera != null) _preview(camera),
          if (_cameraError case final error?)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
          else if (_tired)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _open,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.circle_play,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.tapToContinue,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_cameraError == null)
            Align(alignment: Alignment.bottomCenter, child: _panel()),
        ],
      ),
    );
  }

  /// The feed filling the pane, and what is drawn on it. Both are laid out in
  /// the whole upright frame, so the square and the boxes sit exactly where
  /// they are in the picture that is sent, whatever the pane cuts off.
  Widget _preview(CameraController camera) => LayoutBuilder(
    builder: (context, room) {
      final sensor = camera.value.previewSize!;
      final scale = math.max(
        room.maxWidth / sensor.shortestSide,
        room.maxHeight / sensor.longestSide,
      );
      final width = sensor.shortestSide * scale;
      final height = sensor.longestSide * scale;

      return ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: (room.maxWidth - width) / 2,
              top: (room.maxHeight - height) / 2,
              width: width,
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CameraPreview(camera),
                  if (!widget.several)
                    Center(
                      child: Container(
                        width: width * kSquarePart,
                        height: width * kSquarePart,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white70, width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  for (final shown in _items) _box(shown, Size(width, height)),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _box(({RecognizedItem item, bool sure}) shown, Size frame) {
    final [left, top, right, bottom] = shown.item.box!;
    final name = shown.item.candidates.first.product.name;

    return Positioned(
      left: left * frame.width,
      top: top * frame.height,
      width: (right - left) * frame.width,
      height: (bottom - top) * frame.height,
      child: GestureDetector(
        onTap: () => _pickItem(shown),
        child: Container(
          alignment: Alignment.topLeft,
          decoration: BoxDecoration(
            border: Border.all(
              color: shown.sure ? Colors.white : Colors.white54,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Container(
            color: Colors.black54,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              shown.sure ? name : '$name?',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    final c = context.c;
    final l = context.l;
    final problem = _problem;
    final named = _named;
    final unknown =
        problem == null &&
        !widget.several &&
        named == null &&
        _state == ScanState.unknown;
    final title =
        problem ??
        (widget.several
            ? (_items.isEmpty ? l.cameraChecking : null)
            : named != null
            ? null
            : switch (_state) {
                ScanState.checking || ScanState.found => l.cameraChecking,
                ScanState.probably => l.cameraProbably,
                ScanState.choose => l.cameraChoose,
                ScanState.unknown => l.cameraUnknown,
              });
    final waiting = title == l.cameraChecking;

    if (waiting && _camera == null) return const SizedBox.shrink();

    final tiles = problem != null || named != null
        ? const <Widget>[]
        : widget.several
        ? _severalTiles()
        : [
            for (final candidate in _list.take(6))
              ProductTile(
                key: ValueKey(candidate.productId),
                product: candidate.product,
                onTap: () => _pick(candidate),
              ),
          ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (waiting) ...[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: problem == null
                              ? c.text
                              : _problemIsFault
                              ? c.error
                              : c.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (named != null)
            Padding(
              padding: EdgeInsets.fromLTRB(12, title == null ? 0 : 10, 12, 0),
              child: Semantics(
                liveRegion: true,
                child: ProductTile(
                  key: ValueKey(named.productId),
                  product: named,
                  footer: _numbers(named, _branches),
                  onTap: () => _cover(() => widget.onOpen(named)),
                ),
              ),
            ),
          if (tiles.isNotEmpty) ...[
            if (title != null) const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final (i, tile) in tiles.indexed)
                    Container(
                      width: 250,
                      margin: EdgeInsets.only(left: i == 0 ? 0 : 8),
                      child: tile,
                    ),
                ],
              ),
            ),
          ],
          if (unknown || _barcodeInstead)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: () => widget.onBarcode(_loop.lastPicture),
                    child: Text(l.scanBarcode),
                  ),
                  if (unknown) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        final picture = _loop.lastPicture;

                        _cover(() => widget.onSearch(picture));
                      },
                      child: Text(l.searchByName),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The price, how many there are, and at which branches.
  Widget _numbers(BarcodeLookup product, List<ProductLocationStock>? rows) {
    final c = context.c;
    final l = context.l;
    // Counted as the stock sheet does, so the two never disagree.
    final total =
        rows?.fold<int>(0, (sum, r) => sum + r.availableQuantity) ??
        product.stockAmount;
    final held = [...?rows?.where((r) => r.availableQuantity > 0)]
      ..sort((a, b) => b.availableQuantity.compareTo(a.availableQuantity));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            ProductPriceText(
              price: product.price,
              discountPrice: product.discountPrice,
              fontSize: 16,
            ),
            Text(
              total > 0 ? '${l.total} $total' : l.outOfStock,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: total > 0 ? c.text : c.error,
              ),
            ),
          ],
        ),
        if (held.isNotEmpty)
          Text(
            [
              for (final r in held) '${r.locationName} ${r.availableQuantity}',
            ].join('  ·  '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
      ],
    );
  }

  /// Equal products together, with how many of them are in view.
  List<Widget> _severalTiles() {
    final groups = <String, List<({RecognizedItem item, bool sure})>>{};

    for (final shown in _items) {
      (groups[shown.item.candidates.first.productId] ??= []).add(shown);
    }

    return [
      for (final MapEntry(key: id, value: group) in groups.entries)
        () {
          final best = group.firstWhere(
            (s) => s.sure,
            orElse: () => group.first,
          );

          return ProductTile(
            key: ValueKey(id),
            product: best.item.candidates.first.product,
            count: group.length,
            sure: best.sure,
            footer: widget.live
                ? _numbers(best.item.candidates.first.product, null)
                : null,
            onTap: () => _pickItem(best),
          );
        }(),
    ];
  }
}
