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
import 'inventory_screen.dart' show selectedLocationProvider, stockListProvider;

/// Counting a shelf: scan everything, check the list, apply it in one go.
///
/// The scanner already had a rapid mode that sent ±1 per scan. That is the
/// right tool for receiving a delivery and the wrong one for a stocktake:
/// every scan is a separate write, a mis-scan is already in the database
/// before you see it, and a shelf counted in a cellar with no signal is a
/// shelf counted twice. Here the scans are a local tally until the operator
/// says apply — and then each line is sent as "this shelf holds N", which is
/// what a count means and what makes it safe to replay from the offline queue.
class StocktakeScreen extends ConsumerStatefulWidget {
  const StocktakeScreen({super.key});

  @override
  ConsumerState<StocktakeScreen> createState() => _StocktakeScreenState();
}

class _StocktakeScreenState extends ConsumerState<StocktakeScreen> {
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

  /// Counted lines, newest first — the one just scanned is the one being
  /// looked at, so it belongs at the top rather than at the end of a list
  /// that has to be scrolled.
  final _lines = <_CountLine>[];

  bool _busy = false;
  bool _applying = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final code = capture.barcodes.firstOrNull?.rawValue;

    if (code == null || code.isEmpty || _busy || _applying) return;

    // Already counted: another scan of the same item is another unit of it,
    // and costs no lookup.
    final existing = _lines.indexWhere((line) => line.code == code);

    if (existing >= 0) {
      HapticFeedback.selectionClick();
      setState(() => _lines[existing].counted += _lines[existing].packQuantity);

      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final found = await ref.read(barcodeRepositoryProvider).lookup(code);

      HapticFeedback.selectionClick();

      setState(() {
        _lines.insert(
          0,
          _CountLine(
            code: code,
            productId: found.productId,
            name: found.name,
            sku: found.sku,
            image: found.coverImage,
            onHand: found.stockAmount,
            packQuantity: found.packQuantity,
            counted: found.packQuantity,
          ),
        );
      });
    } on ApiException catch (e) {
      HapticFeedback.heavyImpact();
      setState(
        () => _error = e.status == 404 ? context.l.productNotFound : e.message,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Sends every line as an absolute quantity. One failure does not stop the
  /// rest: a shelf of 40 lines where one product has been deleted should
  /// still count the other 39, and the operator is told how many did not go.
  Future<void> _apply() async {
    setState(() => _applying = true);

    // Taken before the camera is stopped: everything after that await is
    // across an async gap, and this context may not be mounted by then.
    final repo = ref.read(stockRepositoryProvider);
    final locationId = ref.read(selectedLocationProvider);
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await _controller.stop();

    var done = 0;
    var failed = 0;
    var queued = false;

    for (final line in _lines) {
      try {
        await repo.setQuantity(
          line.productId,
          line.counted,
          locationId: locationId,
          label: line.name,
        );
        done++;
      } on WriteQueued {
        // No signal: it is in the queue and will go out on its own. Counts
        // as done for the operator — their work is not lost.
        queued = true;
        done++;
      } on ApiException {
        failed++;
      }
    }

    ref.invalidate(stockListProvider);

    if (!mounted) return;

    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            if (queued) l.savedOffline else l.stocktakeApplied(done),
            if (failed > 0) l.stocktakeFailed(failed),
          ].join(' · '),
        ),
      ),
    );
  }

  Future<void> _confirmLeave() async {
    final navigator = Navigator.of(context);
    final l = context.l;

    if (_lines.isEmpty) {
      navigator.pop();

      return;
    }

    await _controller.stop();

    if (!mounted) return;

    final ok = await confirmSheet(
      context,
      title: l.discardCount,
      confirmLabel: l.discard,
      destructive: true,
    );

    if (!mounted) return;

    if (ok) {
      navigator.pop();
    } else {
      await _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final total = _lines.fold<int>(0, (sum, line) => sum + line.counted);

    return PopScope(
      canPop: _lines.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          shape: const Border(),
          title: Text(l.stocktake),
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
            // What matters is the list of what has been counted so far, and
            // it is what an operator checks between scans.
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
                        // live camera feed, so the contrast has to hold
                        // against whatever the lens is pointed at.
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
              child: _lines.isEmpty
                  ? EmptyState(
                      message: l.stocktakeStart,
                      icon: Icons.qr_code_scanner_rounded,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: _lines.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, thickness: 1, color: c.border),
                      itemBuilder: (context, i) => _LineRow(
                        line: _lines[i],
                        enabled: !_applying,
                        onChanged: (value) =>
                            setState(() => _lines[i].counted = value),
                        onRemove: () => setState(() => _lines.removeAt(i)),
                      ),
                    ),
            ),
            _ApplyBar(
              lines: _lines.length,
              units: total,
              busy: _applying,
              onApply: _lines.isEmpty || _applying ? null : _apply,
            ),
          ],
        ),
      ),
    );
  }
}

/// One product on the count sheet. Mutable on purpose: this is a scratch pad
/// that lives for the length of one shelf, not a model that round-trips.
class _CountLine {
  _CountLine({
    required this.code,
    required this.productId,
    required this.name,
    required this.sku,
    required this.image,
    required this.onHand,
    required this.packQuantity,
    required this.counted,
  });

  final String code;
  final String productId;
  final String name;
  final String sku;
  final String? image;

  /// What the system thought was there before the count.
  final int onHand;

  /// One scan of a case barcode is this many units.
  final int packQuantity;

  int counted;
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final _CountLine line;
  final bool enabled;
  final ValueChanged<int> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final difference = line.counted - line.onHand;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            EntityThumb(path: line.image, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.name,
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
                      Text(
                        '${l.onHandNow} ${line.onHand}',
                        style: TextStyle(fontSize: 11.5, color: c.textMuted),
                      ),
                      if (difference != 0) ...[
                        const SizedBox(width: 8),
                        // The number the count exists to find.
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
                  ),
                ],
              ),
            ),
            _Stepper(
              value: line.counted,
              enabled: enabled,
              onChanged: onChanged,
            ),
            IconButton(
              onPressed: enabled ? onRemove : null,
              icon: Icon(Icons.close_rounded, size: 18, color: c.textMuted),
              tooltip: l.delete,
            ),
          ],
        ),
      ),
    );
  }
}

/// Minus, the count, plus. A mis-scan is corrected here rather than by
/// starting the shelf again.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: Icons.remove_rounded,
            // Zero is a real count — the shelf is empty — so it stops there
            // rather than going negative.
            onTap: enabled && value > 0 ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 34,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            onTap: enabled ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(
          icon,
          size: 17,
          color: onTap == null ? c.textDisabled : c.textSecondary,
        ),
      ),
    );
  }
}

/// The commit. Shows what is about to happen — how many products, how many
/// units — because this is the one irreversible moment in the session.
class _ApplyBar extends StatelessWidget {
  const _ApplyBar({
    required this.lines,
    required this.units,
    required this.busy,
    required this.onApply,
  });

  final int lines;
  final int units;
  final bool busy;
  final VoidCallback? onApply;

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
                  onPressed: onApply,
                  child: busy
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.primaryForeground,
                          ),
                        )
                      : SegmentLabel(l.applyCounts(lines)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
