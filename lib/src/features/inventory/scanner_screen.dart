import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import 'inventory_screen.dart' show reloadStock;
import 'product_stock_sheet.dart';
import 'recognition/camera_search_screen.dart';
import 'stock_adjust_sheet.dart';
import '../../widgets/press.dart';

/// Phone camera as a barcode scanner.
///
/// A scan resolves through `GET Product/barcode/{code}`, which also falls back
/// to an SKU match — `matchedBy` says which, and `packQuantity` is how many
/// units one scan stands for (a case barcode can be 12).
///
/// Theme exception: the viewfinder chrome is fixed black/white in both themes.
/// It sits over a live camera feed, not over an app surface, so a semantic
/// token would be the wrong thing — the contrast has to hold against whatever
/// the camera is pointed at. The bottom control bar below it is themed.
///
/// Two modes, because the two warehouse jobs are different:
///  * Find — show the product and, under it, how many of it each branch
///    holds right now; the adjust sheet is one tap further, on the branch
///    whose number is wrong.
///  * Count — find the product, then type how many to add or remove. It used
///    to add one per scan, which counted a box twice whenever it was read
///    twice.
///
/// Where the store has it on, Camera stands next to Barcode and names a
/// product by its looks ([CameraSearchScreen]). It opens the same two sheets, so a camera match never
/// changes a number by itself.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.itf14,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );

  bool _rapidCount = false;
  int _delta = 1;
  bool _busy = false;
  String? _lastCode;
  String? _message;
  bool _messageIsError = false;

  /// The product sheet is up: the viewfinder behind it goes quiet — no
  /// spinner, no reticle, no live feed.
  bool _sheetOpen = false;

  /// A picture the camera could not name, kept for the barcode that will.
  Uint8List? _unnamed;

  Future<void> _openCamera() async {
    if (_busy || _sheetOpen) return;

    setState(() {
      _sheetOpen = true;
      _message = null;
    });

    final exit = await openCameraSearch(
      context,
      _controller,
      // Looking up only reads, so nothing has to stop for it. Counting asks
      // for a number each time.
      live: !_rapidCount,
      onProduct: (found) async {
        await _present(found);

        return null;
      },
    );

    if (mounted) {
      setState(() {
        _sheetOpen = false;
        _unnamed = exit?.unnamed;
      });
    }
  }

  /// The sheet a product opens.
  Future<void> _present(BarcodeLookup found) async {
    await (_rapidCount ? _openAdjust(found) : _openStock(found));

    // It may have written a number.
    if (mounted) reloadStock(ref);
  }

  Future<void> _openFound(BarcodeLookup found) async {
    // The camera off while a sheet is up: a scanner that keeps firing behind a
    // modal re-reads the same box and stacks sheets on top of it.
    setState(() => _sheetOpen = true);
    await _controller.stop();

    if (!mounted) return;

    await _present(found);

    final unnamed = _unnamed;

    _unnamed = null;

    if (unnamed != null && mounted) {
      await offerView(context, ref, found, unnamed);
    }

    if (mounted) {
      setState(() => _sheetOpen = false);
      await _controller.start();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final code = capture.barcodes.firstOrNull?.rawValue;

    if (code == null || code.isEmpty || _busy) return;

    // Read just before the camera changed hands.
    if (_sheetOpen) return;

    // noDuplicates already de-bounces, but a re-entered frame after an error
    // would otherwise retry in a tight loop.
    if (code == _lastCode && _messageIsError) return;

    setState(() {
      _busy = true;
      _lastCode = code;
      _message = null;
    });

    final l = context.l;
    final repo = ref.read(barcodeRepositoryProvider);

    try {
      // Both modes find the product first. Count no longer adds one per
      // scan: the operator types how many arrived (or left) in the sheet,
      // so a box scanned twice is not counted twice.
      final found = await repo.lookup(code);

      if (!mounted) return;

      // The lookup is done; the spinner must not keep turning behind the
      // sheet for as long as the operator reads it.
      setState(() => _busy = false);

      await _openFound(found);
    } on ApiException catch (e) {
      _show(e.status == 404 ? l.productNotFound : e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// What the scan answers: this is the product, and this is how many of it
  /// sit at each branch.
  ///
  /// It used to open the adjust sheet straight away, against one pooled
  /// number — which answered a question nobody on a shop floor asks first.
  Future<void> _openStock(BarcodeLookup found) => showProductStockSheet(
    context,
    productId: found.productId,
    productName: found.name,
    sku: found.sku,
    price: found.price,
    discountPrice: found.discountPrice,
    image: found.coverImage,
    stockPhotos: found.stockPhotos,
    packQuantity: found.packQuantity,
  );

  /// Count mode: the product, and a number to type — prefilled with the
  /// pack size, on Add or Remove as the switch below the camera says.
  Future<void> _openAdjust(BarcodeLookup found) => showStockAdjustSheet(
    context,
    productId: found.productId,
    productName: found.name,
    currentQuantity: found.stockAmount,
    packQuantity: found.packQuantity,
    initialMode: _delta > 0 ? AdjustMode.add : AdjustMode.remove,
  );

  void _show(String message, {required bool isError}) {
    if (!mounted) return;

    setState(() {
      _message = message;
      _messageIsError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: const Border(),
        title: Text(l.scanBarcode),
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(LucideIcons.flashlight),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        error.errorCode ==
                                MobileScannerErrorCode.permissionDenied
                            ? l.cameraPermissionNeeded
                            : l.somethingWentWrong,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
                // Covers the stopped camera while the product sheet is up.
                if (_sheetOpen) const ColoredBox(color: Colors.black),
                // Reticle.
                if (!_sheetOpen)
                  Center(
                    child: Container(
                      width: 240,
                      height: 150,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white70, width: 2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                if (_busy && !_sheetOpen)
                  const Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                if (_message != null)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: (_messageIsError ? c.error : c.success)
                            .withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _messageIsError
                                ? LucideIcons.circle_exclamation_point
                                : LucideIcons.circle_check,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              _message!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            color: c.card,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  CameraModeSwitch(
                    onCamera: _openCamera,
                    padding: const EdgeInsets.only(bottom: 10),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _rapidCount,
                    onChanged: ticked((v) => setState(() => _rapidCount = v)),
                    title: Text(
                      l.countStock,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    subtitle: Text(
                      _rapidCount ? l.receiveStock : l.scanToFind,
                      style: TextStyle(fontSize: 13, color: c.textMuted),
                    ),
                  ),
                  if (_rapidCount)
                    SegmentedSwitch(
                      labels: [l.addQuantity, l.removeQuantity],
                      selected: _delta == 1 ? 0 : 1,
                      onSelect: (i) =>
                          setState(() => _delta = i == 0 ? 1 : -1),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
