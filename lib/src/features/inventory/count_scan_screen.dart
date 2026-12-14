import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../models/inventory.dart';

/// Counting a shelf with the camera, against a count sheet that lives on the
/// server.
///
/// A scan finds the product and asks how many; that number goes up as one
/// `POST …/scan` with `quantity`, and the answer says what that product now
/// stands at on the sheet. That is what makes a
/// second scan of the same box two units rather than one, lets a case barcode
/// count as its pack quantity, and lets two people count two aisles of the
/// same sheet at once.
///
/// With no signal the scan is parked in the offline queue instead and shows as
/// pending — it stands for the one scan it was, and goes out on its own. What
/// never happens is a scan that is silently lost.
class CountScanScreen extends ConsumerStatefulWidget {
  const CountScanScreen({super.key, required this.countId, this.locationName});

  final String countId;
  final String? locationName;

  @override
  ConsumerState<CountScanScreen> createState() => _CountScanScreenState();
}

class _CountScanScreenState extends ConsumerState<CountScanScreen> {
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

  /// What this session has scanned, newest first — the one just scanned is
  /// the one being looked at, so it belongs at the top rather than at the end
  /// of a list that has to be scrolled.
  final _scans = <_Scan>[];

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A quantity sheet is up: the camera is stopped and further reads are
  /// ignored, so one box is never counted twice by being held in view.
  bool _asking = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    final code = capture.barcodes.firstOrNull?.rawValue;

    if (code == null || code.isEmpty || _busy || _asking) return;

    setState(() {
      _asking = true;
      _error = null;
    });

    await _controller.stop();

    try {
      await _countOne(code);
    } finally {
      if (mounted) {
        setState(() => _asking = false);
        await _controller.start();
      }
    }
  }

  /// Find the product, ask how many, then send that number once.
  ///
  /// It used to send one unit per camera read, which meant a box held in view
  /// kept counting itself.
  Future<void> _countOne(String code) async {
    final l = context.l;

    setState(() => _busy = true);

    BarcodeLookup? found;

    try {
      found = await ref.read(barcodeRepositoryProvider).lookup(code);
    } on ApiException catch (e) {
      // No signal: still let them type the number; it queues against the
      // code. Anything else (404, …) is a real answer and is shown.
      if (e.status != 0) {
        HapticFeedback.heavyImpact();

        if (mounted) {
          setState(() {
            _busy = false;
            _error = e.status == 404 ? l.productNotFound : e.message;
          });
        }

        return;
      }
    }

    if (!mounted) return;

    setState(() => _busy = false);
    HapticFeedback.selectionClick();

    final quantity = await showKomeroSheet<int>(
      context,
      title: found?.name ?? code,
      subtitle: found == null
          ? null
          : [
              if (found.sku.isNotEmpty) found.sku,
              if (found.packQuantity > 1)
                l.packQuantityNote(found.packQuantity),
            ].join('  ·  '),
      builder: (_) => _QuantityForm(initial: found?.packQuantity ?? 1),
    );

    if (quantity == null || quantity <= 0 || !mounted) return;

    // By SKU when we have it: a case barcode may be multiplied by its pack
    // size on the server, and the number typed here is already units.
    final key = (found?.sku ?? '').isNotEmpty ? found!.sku : code;
    final repo = ref.read(inventoryRepositoryProvider);

    setState(() => _busy = true);

    try {
      final result = await repo.scanCount(
        widget.countId,
        key,
        quantity: quantity,
      );

      HapticFeedback.selectionClick();

      if (mounted) {
        setState(() {
          _scans.insert(
            0,
            _Scan(
              code: code,
              name: result.line.name,
              added: result.added,
              counted: result.line.counted,
              current: result.line.current,
            ),
          );
        });
      }
    } on ApiException catch (e) {
      if (e.status != 0) {
        HapticFeedback.heavyImpact();

        if (mounted) setState(() => _error = e.message);
      } else {
        await _queue(key, repo, quantity: quantity, name: found?.name);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _queue(
    String code,
    InventoryRepository repo, {
    required int quantity,
    String? name,
  }) async {
    try {
      await repo.queueScan(widget.countId, code, quantity: quantity);
    } on WriteQueued {
      HapticFeedback.selectionClick();

      if (mounted) {
        setState(
          () => _scans.insert(
            0,
            _Scan(code: code, name: name, added: quantity, pending: true),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final units = _scans.fold<int>(0, (sum, scan) => sum + scan.added);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: const Border(),
        title: Text(widget.locationName ?? l.scanToCount),
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          // Deliberately short: the camera is a tool here, not the screen.
          // What matters is the list of what has been counted so far, and it
          // is what an operator checks between scans.
          SizedBox(
            height: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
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
                ),
                Center(
                  child: Container(
                    width: 210,
                    height: 110,
                    decoration: BoxDecoration(
                      // Theme exception, as in the scanner: this sits over a
                      // live camera feed, so the contrast has to hold against
                      // whatever the lens is pointed at.
                      border: Border.all(color: Colors.white70, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (_busy)
                  const Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                if (_error case final message?)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: c.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        message,
                        style: TextStyle(
                          color: c.onOverlay,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _scans.isEmpty
                ? EmptyState(
                    message: l.stocktakeStart,
                    icon: Icons.qr_code_scanner_rounded,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: _scans.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, thickness: 1, color: c.border),
                    itemBuilder: (_, i) => _ScanRow(scan: _scans[i]),
                  ),
          ),
          _DoneBar(
            units: units,
            onDone: () => Navigator.of(context).pop(_scans.isNotEmpty),
          ),
        ],
      ),
    );
  }
}

/// One scan as the sheet answered it.
class _Scan {
  _Scan({
    required this.code,
    this.name,
    this.added = 1,
    this.counted,
    this.current,
    this.pending = false,
  });

  final String code;
  final String? name;

  /// Units this scan put on the line — a case barcode counts as its pack.
  final int added;

  /// Where the line stands now, and what the system holds at the branch.
  final int? counted;
  final int? current;

  /// Parked in the offline queue: counted by the operator, not yet by the
  /// server.
  final bool pending;
}

class _ScanRow extends StatelessWidget {
  const _ScanRow({required this.scan});

  final _Scan scan;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final difference = scan.counted == null || scan.current == null
        ? null
        : scan.counted! - scan.current!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scan.name ?? scan.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (scan.pending)
                      Text(
                        l.savedOffline,
                        style: TextStyle(fontSize: 11.5, color: c.warning),
                      )
                    else ...[
                      Text(
                        '${l.expectedQty} ${scan.current}',
                        style: TextStyle(fontSize: 11.5, color: c.textMuted),
                      ),
                      if (difference != null && difference != 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          difference > 0 ? '+$difference' : '$difference',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: difference > 0 ? c.success : c.warning,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                scan.counted?.toString() ?? '+${scan.added}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: c.text,
                ),
              ),
              Text(
                l.counted,
                style: TextStyle(fontSize: 11, height: 1.2, color: c.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The scans are already on the sheet, so this bar is not a commit — it only
/// says what this pass added and takes the operator back to the sheet, where
/// applying it lives.
class _DoneBar extends StatelessWidget {
  const _DoneBar({required this.units, required this.onDone});

  final int units;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$units',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l.counted,
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FilledButton(
                  onPressed: onDone,
                  child: SegmentLabel(l.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many of the scanned product — a number pad, prefilled with the pack
/// size. Pops with the number.
class _QuantityForm extends StatefulWidget {
  const _QuantityForm({required this.initial});

  final int initial;

  @override
  State<_QuantityForm> createState() => _QuantityFormState();
}

class _QuantityFormState extends State<_QuantityForm> {
  late final _controller = TextEditingController(text: '${widget.initial}')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.initial}'.length,
    );

  int get _value => int.tryParse(_controller.text.trim()) ?? 0;

  void _step(int by) {
    final next = (_value + by).clamp(1, 999999);

    setState(() => _controller.text = '$next');
  }

  void _submit() {
    if (_value <= 0) return;

    Navigator.of(context).pop(_value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton.outlined(
              onPressed: () => _step(-1),
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 12),
            IconButton.outlined(
              onPressed: () => _step(1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _value > 0 ? _submit : null,
          child: Text(l.addQuantity),
        ),
      ],
    );
  }
}
