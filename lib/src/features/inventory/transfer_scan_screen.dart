import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import 'add_unlisted.dart';
import 'recognition/camera_search_screen.dart';
import 'scan_pane.dart';

/// Collecting or counting a transfer with the camera. One scan is one unit,
/// asked for nothing and sent at once; the server answers the new total.
class TransferScanScreen extends ConsumerStatefulWidget {
  const TransferScanScreen({
    super.key,
    required this.transferId,
    required this.step,
    required this.names,
  });

  final String transferId;

  /// The step the scans belong to. Once somebody else finishes it, the server
  /// refuses them and this screen closes.
  final TransferStatus step;

  /// Product id → name: a scan answers only the id.
  final Map<String, String> names;

  @override
  ConsumerState<TransferScanScreen> createState() => _TransferScanScreenState();
}

typedef _Scan = ({String name, int? total});

class _TransferScanScreenState extends ConsumerState<TransferScanScreen> {
  final _controller = MobileScannerController(
    // Every frame, so that [_gate] can tell a held box from the next one.
    detectionSpeed: DetectionSpeed.normal,
    formats: kProductCodes,
  );
  final _gate = ScanGate();
  late final _names = {...widget.names};

  /// Newest first. A null total is a scan parked until there is a signal.
  final _scans = <_Scan>[];

  /// Scans go out one after another, so a fast hand loses none.
  Future<void> _sending = Future.value();
  int _waiting = 0;
  bool _over = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Looking with the camera instead: the barcode scanner stays off.
  bool _away = false;

  Future<void> _openCamera() async {
    if (_away) return;

    _away = true;
    // A question about the last scan has the camera to itself first.
    await _sending;

    if (mounted && !_over) {
      await openCameraSearch(
        context,
        _controller,
        onProduct: _addSeen,
        actionLabel: context.l.addQuantity,
      );
    }

    _away = false;
  }

  /// A product the camera named. A barcode is certain and counts at once; this
  /// is only likely, so it asks. Answers what to say over the camera, which
  /// hides the list.
  Future<String?> _addSeen(BarcodeLookup product) async {
    final code = product.code;

    if (code == null) return context.l.productHasNoCode;

    final yes = await confirmSheet(
      context,
      title: product.name,
      message: [code, ...product.variant].join('  ·  '),
      confirmLabel: context.l.addQuantity,
    );

    if (!yes || !mounted) return null;

    _names[product.productId] = product.name;

    final before = _scans.length;

    setState(() {
      _error = null;
      _waiting++;
    });
    await (_sending = _sending.then((_) => _send(code)));

    if (_error != null || _scans.length == before) return _error;

    final scan = _scans.first;

    return '${scan.name}: ${scan.total ?? '+1'}';
  }

  void _onDetect(BarcodeCapture capture) {
    if (_away) return;

    final now = DateTime.now();

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue;

      if (code == null || code.isEmpty || !_gate.accepts(code, now)) continue;

      HapticFeedback.selectionClick();
      setState(() => _waiting++);
      _sending = _sending.then((_) => _send(code));
    }
  }

  /// The camera stays off while the question is up, and the box still in view
  /// afterwards is not one more unit.
  Future<bool> _ask(UnlistedProduct product, String code) async {
    HapticFeedback.heavyImpact();
    if (!_away) await _controller.stop();

    if (!mounted) return false;

    final l = context.l;
    final yes = await askToAdd(
      context,
      product,
      question: l.transferAddQuestion,
      confirmLabel: l.transferAdd,
    );

    if (mounted && !_away) {
      await _controller.start();
      _gate.accepts(code, DateTime.now());
    }

    return yes;
  }

  Future<void> _send(String code) async {
    if (_over || !mounted) return;

    final l = context.l;
    final repo = ref.read(inventoryRepositoryProvider);
    String? added;

    try {
      ({String productId, int quantity}) result;

      try {
        result = await repo.scanTransfer(widget.transferId, widget.step, code);
      } on ApiException catch (e) {
        final product = unlistedProduct(e, 'product_not_in_transfer');

        if (product == null) rethrow;
        if (!mounted || !await _ask(product, code)) return;

        added = _names[product.productId] = product.label;
        result = await repo.scanTransfer(
          widget.transferId,
          widget.step,
          code,
          addNew: true,
        );
      }

      _show((name: _names[result.productId] ?? code, total: result.quantity));
    } on WriteQueued {
      _show((name: added ?? code, total: null));
    } on ApiException catch (e) {
      HapticFeedback.heavyImpact();

      final reason = l.transferError(e.errorCode) ?? e.message;

      if (!mounted) return;

      if (e.errorCode == 'transfer_step_finished' ||
          e.errorCode == 'transfer_not_found' ||
          e.errorCode == 'branch_denied') {
        _over = true;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(reason)));

        // The camera may be open on top of this one.
        final here = ModalRoute.of(context);

        Navigator.of(context)
          ..popUntil((route) => route == here || route.isFirst)
          ..pop();

        return;
      }

      setState(() => _error = '$code: $reason');
    } finally {
      if (mounted) setState(() => _waiting--);
    }
  }

  void _show(_Scan scan) {
    if (!mounted) return;

    setState(() {
      _error = null;
      _scans.insert(0, scan);
    });
  }

  /// Not before the last scan has its answer: the transfer behind this screen
  /// is read again when it closes.
  Future<void> _close() async {
    await _sending;

    if (mounted && !_over) {
      _over = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return PopScope(
      canPop: _waiting == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          // Theme exception, as in the count scanner: over a camera feed.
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
            ScanPane(
              controller: _controller,
              onDetect: _onDetect,
              busy: _waiting > 0,
              error: _error,
            ),
            CameraModeSwitch(
              onCamera: _openCamera,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            ),
            Expanded(
              child: _scans.isEmpty
                  ? EmptyState(
                      message: l.stocktakeStart,
                      icon: LucideIcons.scan_barcode,
                    )
                  : ListView.separated(
                      itemCount: _scans.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, thickness: 1, color: c.border),
                      itemBuilder: (_, i) => _ScanRow(_scans[i]),
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _close, child: Text(l.close)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanRow extends StatelessWidget {
  const _ScanRow(this.scan);

  final _Scan scan;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = scan.total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scan.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                ),
                if (total == null)
                  Text(
                    context.l.savedOffline,
                    style: TextStyle(fontSize: 12, color: c.warning),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            total == null ? '+1' : '$total',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: c.text,
            ),
          ),
        ],
      ),
    );
  }
}
