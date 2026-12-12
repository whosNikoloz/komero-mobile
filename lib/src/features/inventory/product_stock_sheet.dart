import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import 'movements_screen.dart';
import 'stock_adjust_sheet.dart';

/// What one product has, branch by branch — the mobile answer to the web
/// stock table's row of columns, which does not fit on a phone.
///
/// Opened from a balances row, and from a scan — which is the question the
/// shop floor actually asks: what is this, and how many of it are where. It
/// reads first (the units per branch, what is reserved), and offers the two
/// things an operator does next: change the number at one branch, or look at
/// why it is what it is.
///
/// [sku], [price] and [image] are what a scan already knows about the product;
/// they draw the identification line, so the operator can see they scanned the
/// right box before reading any number. A balances row leaves them out — the
/// product is the row they just tapped.
Future<void> showProductStockSheet(
  BuildContext context, {
  required String productId,
  required String productName,
  required bool canManage,
  String? sku,
  num? price,
  String? image,
  int packQuantity = 1,
}) {
  // A scan draws its own identification block (picture, name, SKU), so the
  // sheet's subtitle would print the name a second line above it.
  final identified = sku != null || image != null;

  return showKomeroSheet<void>(
    context,
    title: context.l.stockByBranch,
    subtitle: identified ? null : productName,
    builder: (_) => _ProductStockSheet(
      productId: productId,
      productName: productName,
      canManage: canManage,
      sku: sku,
      price: price,
      image: image,
      packQuantity: packQuantity,
    ),
    actions: [
      Builder(
        builder: (sheetContext) => OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(sheetContext);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MovementsScreen(
                  productId: productId,
                  productName: productName,
                ),
              ),
            );
          },
          icon: const Icon(Icons.history, size: 18),
          label: Text(context.l.invMovements),
        ),
      ),
    ],
  );
}

class _ProductStockSheet extends ConsumerStatefulWidget {
  const _ProductStockSheet({
    required this.productId,
    required this.productName,
    required this.canManage,
    required this.sku,
    required this.price,
    required this.image,
    required this.packQuantity,
  });

  final String productId;
  final String productName;
  final bool canManage;
  final String? sku;
  final num? price;
  final String? image;

  /// One scan of this code stands for this many units — the adjust sheet
  /// opens with it so a case is not counted as a single.
  final int packQuantity;

  @override
  ConsumerState<_ProductStockSheet> createState() => _ProductStockSheetState();
}

class _ProductStockSheetState extends ConsumerState<_ProductStockSheet> {
  List<ProductLocationStock>? _rows;
  Object? _error;
  StreamSubscription<List<ProductLocationStock>>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Cached-then-fresh on open: scanning the same shelf twice in a morning is
  /// the normal case, and the second scan should not wait on a round trip to
  /// say what the first one said. After a write it reads fresh only — showing
  /// the number the operator just replaced, even for a moment, would read as
  /// the write having failed.
  void _load({bool fresh = false}) {
    _sub?.cancel();

    final repo = ref.read(locationRepositoryProvider);
    final rows = fresh
        ? repo.forProduct(widget.productId).asStream()
        : repo.forProductLive(widget.productId);

    _sub = rows.listen(
      (value) {
        if (!mounted) return;

        setState(() {
          _rows = value;
          _error = null;
        });
      },
      onError: (Object e) {
        if (mounted && _rows == null) setState(() => _error = e);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    if (_error case final error?) {
      return ErrorState(error: error, onRetry: _load);
    }

    final rows = _rows;

    if (rows == null) return const SkeletonList(hasThumb: false, rows: 3);

    // A location that never held the product is noise on a phone; it goes to
    // the bottom rather than between two branches that do hold it.
    final sorted = [...rows]..sort((a, b) {
      if (a.hasRow != b.hasRow) return a.hasRow ? -1 : 1;

      return b.availableQuantity.compareTo(a.availableQuantity);
    });

    final total = rows.fold<int>(0, (sum, r) => sum + r.availableQuantity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.sku != null || widget.image != null) ...[
          Row(
            children: [
              EntityThumb(path: widget.image, size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.productName,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if ((widget.sku ?? '').isNotEmpty) widget.sku!,
                        if (widget.price case final value?) money(value),
                        if (widget.packQuantity > 1)
                          l.packQuantityNote(widget.packQuantity),
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Text(
              '$total',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
                color: c.text,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.available,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final row in sorted)
          _BranchRow(
            row: row,
            onAdjust: widget.canManage
                ? () async {
                    await showStockAdjustSheet(
                      context,
                      productId: widget.productId,
                      productName: widget.productName,
                      currentQuantity: row.quantity,
                      locationId: row.locationId,
                      packQuantity: widget.packQuantity,
                    );

                    if (mounted) _load(fresh: true);
                  }
                : null,
          ),
      ],
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({required this.row, required this.onAdjust});

  final ProductLocationStock row;
  final VoidCallback? onAdjust;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final detail = [
      l.locationKindLabel(row.kind),
      if (row.isWebSource) l.webShopSource,
      if (!row.hasRow) l.notStockedHere,
      if (row.reservedQuantity > 0) '${l.reserved} ${row.reservedQuantity}',
    ].join('  ·  ');

    return InkWell(
      onTap: onAdjust,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: row.hasRow ? c.text : c.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${row.availableQuantity}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: row.availableQuantity <= 0 ? c.textDisabled : c.text,
              ),
            ),
            if (onAdjust != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(Icons.edit_outlined, size: 16, color: c.textMuted),
              ),
          ],
        ),
      ),
    );
  }
}
