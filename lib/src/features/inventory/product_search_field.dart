import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import 'recognition/camera_search_screen.dart';

/// The search box of every product list: type, or point the camera at the
/// product. A scan fills the box, so the list below answers it like any other
/// search and the text can be cleared or corrected.
class ProductSearchField extends StatefulWidget {
  const ProductSearchField({
    super.key,
    required this.onChanged,
    this.autofocus = false,
    this.busy = false,
  });

  final ValueChanged<String> onChanged;
  final bool autofocus;
  final bool busy;

  @override
  State<ProductSearchField> createState() => _ProductSearchFieldState();
}

class _ProductSearchFieldState extends State<ProductSearchField> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _set(String value) {
    _text.text = value;
    widget.onChanged(value);
  }

  Future<void> _scan() async {
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();

    final found = await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(builder: (_) => const _ScanToSearchScreen()),
    );

    if (found != null && mounted) _set(found);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return TextField(
      controller: _text,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.search,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: l.search,
        prefixIcon: const Icon(LucideIcons.search),
        isDense: true,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.busy)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: l.clearRecent,
                        onPressed: () => _set(''),
                        icon: const Icon(LucideIcons.circle_x, size: 18),
                      ),
              ),
            IconButton(
              tooltip: l.scanBarcode,
              onPressed: _scan,
              icon: const Icon(LucideIcons.camera),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reads one code and pops with the text to search for.
///
/// Theme exception, as in the barcode scanner: the chrome sits over a live
/// camera feed, so it is fixed black and white in both themes.
class _ScanToSearchScreen extends ConsumerStatefulWidget {
  const _ScanToSearchScreen();

  @override
  ConsumerState<_ScanToSearchScreen> createState() =>
      _ScanToSearchScreenState();
}

class _ScanToSearchScreenState extends ConsumerState<_ScanToSearchScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _found = false;

  /// Looking with the camera instead.
  bool _away = false;

  /// A picture the camera could not name, kept for the barcode that will.
  Uint8List? _unnamed;

  Future<void> _openCamera() async {
    if (_found || _away) return;

    _away = true;

    final exit = await openCameraSearch(
      context,
      _controller,
      actionLabel: context.l.cameraUseIt,
    );

    _away = false;
    _unnamed = exit?.unnamed;

    if (exit?.product case final product? when mounted) {
      Navigator.of(context).pop(_term(product));
    }
  }

  /// The lists search by name and SKU.
  static String _term(BarcodeLookup product) =>
      product.sku.isNotEmpty ? product.sku : product.name;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final code = capture.barcodes.firstOrNull?.rawValue;

    if (code == null || code.isEmpty || _found || _away) return;

    setState(() => _found = true);
    HapticFeedback.mediumImpact();

    // The lists search by name and SKU, and a printed barcode can be neither,
    // so it is resolved first. An unknown code, or no signal, searches as read.
    var term = code;

    try {
      final product = await ref.read(barcodeRepositoryProvider).lookup(code);

      if (product.sku.isNotEmpty) term = product.sku;

      if (_unnamed case final picture? when mounted) {
        await _controller.stop();

        if (mounted) await offerView(context, ref, product, picture);
      }
    } catch (_) {}

    if (mounted) Navigator.of(context).pop(term);
  }

  @override
  Widget build(BuildContext context) {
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
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? l.cameraPermissionNeeded
                      : l.somethingWentWrong,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 260,
              height: 150,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: _found
                  ? const CircularProgressIndicator(color: Colors.white)
                  : null,
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
              child: Text(
                l.scanToFind,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: CameraModeSwitch(
                onCamera: _openCamera,
                padding: const EdgeInsets.all(16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
