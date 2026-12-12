import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import 'inventory_screen.dart'
    show InventorySection, inventorySwitcher, selectedLocationProvider;
import 'location_chip.dart';
import 'paged_list.dart';

/// The reasons worth a filter chip on a phone. The rest of the enum still
/// arrives and still gets a label — this is the short list an operator asks
/// for ("what did we sell", "what did somebody change by hand").
const _filterReasons = [
  StockMovementReason.webSale,
  StockMovementReason.posSale,
  StockMovementReason.adminSet,
  StockMovementReason.adminAdjust,
  StockMovementReason.count,
  StockMovementReason.transferIn,
  StockMovementReason.transferOut,
  StockMovementReason.returned,
];

/// The stock ledger: every change to a number, newest first.
///
/// This is the screen that answers "where did those eight go" — so a row says
/// what moved, by how much, and what the shelf held afterwards, and nothing
/// else. The branch filter is the same one the balances screen uses, so
/// arriving here from a branch keeps that branch.
class MovementsScreen extends ConsumerStatefulWidget {
  const MovementsScreen({super.key, this.productId, this.productName});

  /// Set when the screen is opened for one product (from its stock sheet).
  final String? productId;
  final String? productName;

  @override
  ConsumerState<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends ConsumerState<MovementsScreen> {
  StockMovementReason? _reason;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locationId = ref.watch(selectedLocationProvider);
    final repo = ref.watch(inventoryRepositoryProvider);

    return AppScaffold(
      title: widget.productName ?? l.invMovements,
      onTitleTap: widget.productId != null
          ? null
          : (titleContext) =>
                inventorySwitcher(titleContext, InventorySection.movements),
      body: Column(
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // Twenty reasons exist and eight are worth a shortcut — too
                // many for a segmented control, and a sideways strip of chips
                // was clipped at both ends on a phone. A menu says the chosen
                // one in full and hides the rest until asked.
                Expanded(
                  child: _ReasonPicker(
                    reason: _reason,
                    onPick: (reason) => setState(() => _reason = reason),
                  ),
                ),
                // One product's history is already narrow enough; a branch
                // switch on top of it only hides rows the operator came for.
                if (widget.productId == null) const LocationChip(),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PagedList<StockMovement>(
              // The filters are the identity of the list: change one and it
              // starts again at page 1 rather than appending to the old rows.
              key: ValueKey('${widget.productId}|$locationId|${_reason?.wire}'),
              fetch: (page) => repo.movements(
                productId: widget.productId,
                locationId: locationId,
                reasons: _reason == null ? const [] : [_reason!],
                page: page,
              ),
              emptyMessage: l.movementsEmpty,
              emptyIcon: Icons.history,
              separator: (context) => Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                color: context.c.border,
              ),
              itemBuilder: (context, movement) => _MovementRow(
                movement: movement,
                showProduct: widget.productId == null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The reason filter: the same pill as the branch picker, with the chosen
/// reason written in it, and every reason the ledger can carry behind it.
class _ReasonPicker extends StatelessWidget {
  const _ReasonPicker({required this.reason, required this.onPick});

  final StockMovementReason? reason;
  final ValueChanged<StockMovementReason?> onPick;

  /// Stands for "every reason": a [PopupMenuButton] reports a null result as
  /// a dismissed menu, so the row would otherwise do nothing when tapped.
  static const _all = '__all__';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final active = reason != null;

    return PopupMenuButton<String>(
      tooltip: l.reasonFilter,
      color: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.border),
      ),
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 220),
      onSelected: (value) {
        HapticFeedback.selectionClick();
        onPick(
          value == _all
              ? null
              : StockMovementReason.values.firstWhere((r) => r.wire == value),
        );
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _all,
          height: 42,
          child: _ReasonRow(label: l.allReasons, selected: reason == null),
        ),
        for (final value in _filterReasons)
          PopupMenuItem(
            value: value.wire,
            height: 42,
            child: _ReasonRow(
              label: l.movementReasonLabel(value),
              selected: reason == value,
            ),
          ),
      ],
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? c.primary.withValues(alpha: 0.10) : c.surfaceHover,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Row(
          children: [
            Icon(
              Icons.filter_list_rounded,
              size: 15,
              color: active ? c.primary : c.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                active ? l.movementReasonLabel(reason!) : l.allReasons,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: active ? c.primary : c.textSecondary,
                ),
              ),
            ),
            Icon(
              Icons.expand_more,
              size: 15,
              color: active ? c.primary : c.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.primary : c.text,
            ),
          ),
        ),
        if (selected) Icon(Icons.check, size: 15, color: c.primary),
      ],
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement, required this.showProduct});

  final StockMovement movement;
  final bool showProduct;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    // A reservation moves no stock, only what is promised away — so the row
    // shows whichever number actually changed rather than a hard zero.
    final delta = movement.quantityDelta != 0
        ? movement.quantityDelta
        : movement.reservedDelta;
    final reservedOnly = movement.quantityDelta == 0 && movement.reservedDelta != 0;
    final colour = delta > 0 ? c.success : (delta < 0 ? c.error : c.textMuted);

    final detail = [
      l.movementReasonLabel(movement.reason),
      if ((movement.locationName ?? '').isNotEmpty) movement.locationName!,
      if ((movement.referenceLabel ?? '').isNotEmpty) movement.referenceLabel!,
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showProduct ? movement.productName : detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  showProduct
                      ? detail
                      : [
                          if ((movement.actor ?? '').isNotEmpty)
                            movement.actor!,
                          shortDate(movement.at),
                        ].join('  ·  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, height: 1.25, color: c.textMuted),
                ),
                if (showProduct) ...[
                  const SizedBox(height: 2),
                  Text(
                    shortDate(movement.at),
                    style: TextStyle(fontSize: 11, height: 1.25, color: c.textDisabled),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                delta > 0 ? '+$delta' : '$delta',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: colour,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                reservedOnly
                    ? l.reserved
                    : '${l.stockAfter} ${movement.quantityAfter}',
                style: TextStyle(fontSize: 11, height: 1.2, color: c.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
