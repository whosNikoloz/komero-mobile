import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../models/me.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/select.dart';
import '../auth/access.dart';
import 'inventory_screen.dart'
    show InventorySection, inventorySwitcher, selectedLocationProvider;
import 'location_chip.dart';
import 'paged_list.dart';
import 'transfer_detail_screen.dart';
import 'transfer_screen.dart';

/// Every transfer and where it stands, and the button that orders the next.
///
/// The branch filter shows every move into *or* out of that branch, which is
/// how the backend reads `locationId` here.
class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key});

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  /// Bumped after a transfer was open, so the list starts again at page 1 and
  /// shows the status it was left in.
  int _reload = 0;

  /// Null is every status.
  TransferStatus? _status;

  Future<void> _create() async {
    HapticFeedback.lightImpact();

    final created = await Navigator.of(context).push<TransferOrder>(
      MaterialPageRoute(builder: (_) => const TransferScreen()),
    );

    if (created != null && mounted) await _open(created.id);
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => TransferDetailScreen(transferId: id)),
    );

    if (mounted) setState(() => _reload++);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locationId = ref.watch(selectedLocationProvider);
    final repo = ref.watch(inventoryRepositoryProvider);

    return AppScaffold(
      title: l.invTransfers,
      onTitleTap: (titleContext) =>
          inventorySwitcher(titleContext, InventorySection.transfers),
      // A plus in the corner, not a slab over the list: the other screens in
      // this tab put their one action there, and the extended button covered
      // the rows an operator scrolls to.
      actions: [
        if (ref.allowed(Perm.inventoryTransfer))
          IconButton(
            tooltip: l.newTransfer,
            onPressed: _create,
            icon: const Icon(LucideIcons.plus),
          ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: SelectPill<TransferStatus?>(
                    title: l.status,
                    expand: true,
                    value: _status,
                    options: [
                      SelectOption(value: null, label: l.transferAnyStatus),
                      for (final status in TransferStatus.values)
                        if (status != TransferStatus.unknown)
                          SelectOption(
                            value: status,
                            label: l.transferStatusLabel(status),
                          ),
                    ],
                    onChanged: (status) => setState(() => _status = status),
                  ),
                ),
                const LocationChip(),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PagedList<TransferOrder>(
              key: ValueKey('$locationId|$_status|$_reload'),
              firstLive: _status == null
                  ? () => repo.transfersLive(locationId: locationId)
                  : null,
              fetch: (page) => repo.transfers(
                locationId: locationId,
                status: _status,
                page: page,
              ),
              emptyMessage: _status == null ? l.transfersEmpty : l.noResults,
              countLabel: l.transferCount,
              emptyIcon: LucideIcons.truck,
              separator: (context) => Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                color: context.c.border,
              ),
              itemBuilder: (context, transfer) => _TransferRow(
                transfer: transfer,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _open(transfer.id);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey, orange, blue, green: the same four as the web admin.
class TransferStatusDot extends StatelessWidget {
  const TransferStatusDot(this.status, {super.key});

  final TransferStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return StatusDot(
      label: context.l.transferStatusLabel(status),
      color: switch (status) {
        TransferStatus.draft || TransferStatus.unknown => c.textMuted,
        TransferStatus.submitted => c.warning,
        TransferStatus.collected => c.info,
        TransferStatus.received => c.success,
      },
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.transfer, required this.onTap});

  final TransferOrder transfer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final t = transfer;

    Widget branch(String? name) => Flexible(
      child: Text(
        name ?? l.location,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      branch(t.fromLocationName),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          LucideIcons.arrow_right,
                          size: 14,
                          color: c.textMuted,
                        ),
                      ),
                      branch(t.toLocationName),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TransferStatusDot(t.status),
                  const SizedBox(height: 4),
                  Text(
                    [
                      shortDate(t.createdAt),
                      l.resultCount(t.products),
                    ].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                  if (t.note case final note? when note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevron_right, size: 18, color: c.textDisabled),
          ],
        ),
      ),
    );
  }
}
