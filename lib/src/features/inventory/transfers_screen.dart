import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/excel.dart';
import '../../models/inventory.dart';
import '../../models/me.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import 'excel_button.dart';
import 'inventory_screen.dart'
    show InventorySection, inventorySwitcher, selectedLocationProvider;
import 'location_chip.dart';
import 'paged_list.dart';
import 'transfer_screen.dart';

/// Moves between branches: what has already gone where, and the button that
/// sends the next one.
///
/// The write side of this already existed as a screen of its own
/// ([TransferScreen]); what was missing is the half an operator asks for the
/// morning after — "did the shoes actually leave the warehouse". The branch
/// filter shows every move into *or* out of that branch, which is how the
/// backend reads `locationId` here.
class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key});

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  /// Bumped after a move is created, so the list starts again at page 1 and
  /// shows what was just sent at the top of it.
  int _reload = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locationId = ref.watch(selectedLocationProvider);
    final repo = ref.watch(inventoryRepositoryProvider);
    final canManage = ref.watch(meProvider).value?.can(Perm.products) ?? false;

    return AppScaffold(
      title: l.invTransfers,
      onTitleTap: (titleContext) =>
          inventorySwitcher(titleContext, InventorySection.transfers),
      // A plus in the corner, not a slab over the list: the other screens in
      // this tab put their one action there, and the extended button covered
      // the rows an operator scrolls to.
      actions: [
        if (canManage)
          IconButton(
            tooltip: l.newTransfer,
            onPressed: () async {
              HapticFeedback.lightImpact();

              await Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const TransferScreen()));

              if (mounted) setState(() => _reload++);
            },
            icon: const Icon(Icons.add),
          ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          const SizedBox(height: 8),
          // Nothing to filter by but the branch, so the pill stands on its
          // own rather than beside an empty control.
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: LocationChip(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PagedList<StockTransfer>(
              key: ValueKey('$locationId|$_reload'),
              fetch: (page) =>
                  repo.transfers(locationId: locationId, page: page),
              emptyMessage: l.transfersEmpty,
              emptyIcon: Icons.swap_horiz,
              separator: (context) => Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                color: context.c.border,
              ),
              itemBuilder: (context, transfer) =>
                  _TransferRow(transfer: transfer),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferRow extends StatefulWidget {
  const _TransferRow({required this.transfer});

  final StockTransfer transfer;

  @override
  State<_TransferRow> createState() => _TransferRowState();
}

class _TransferRowState extends State<_TransferRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final t = widget.transfer;

    return InkWell(
      // The lines are the detail of the row, so they open inside it rather
      // than on a screen of their own — a move is three products, not a
      // document.
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _open = !_open);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          t.fromLocationName ?? l.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.arrow_forward,
                          size: 14,
                          color: c.textMuted,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          t.toLocationName ?? l.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${t.totalQuantity}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                Icon(
                  _open ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: c.textDisabled,
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              [
                shortDate(t.createdAt),
                l.resultCount(t.lines.length),
                if ((t.createdBy ?? '').isNotEmpty) t.createdBy!,
              ].join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.textMuted),
            ),
            if (t.note case final note? when note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                note,
                maxLines: _open ? 4 : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: c.textSecondary,
                ),
              ),
            ],
            if (_open) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: InventoryExcelButton(
                  dense: true,
                  entity: InventoryExcel.transfers,
                  request: () => {'documentId': t.id},
                ),
              ),
              for (final line in t.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.productName ?? line.productId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${line.quantity}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
