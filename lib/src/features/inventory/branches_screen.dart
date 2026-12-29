import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../shell/app_shell.dart' show kNavClearance;
import 'inventory_screen.dart'
    show
        InventorySection,
        inventorySwitcher,
        locationsProvider,
        selectedLocationProvider;
import 'movements_screen.dart';
import '../../widgets/press.dart';

/// The branches, with what each of them holds.
///
/// Read-only on purpose: creating a branch means an address, opening hours, a
/// map and whether shoppers see it — a desk job, and it stays in the web
/// admin. What an operator needs in a stockroom is the list, the totals, and
/// one tap to point the rest of inventory at the branch they are standing in.
class BranchesScreen extends ConsumerWidget {
  const BranchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final locations = ref.watch(locationsProvider);
    final selected = ref.watch(selectedLocationProvider);

    return AppScaffold(
      title: l.invBranches,
      onTitleTap: (titleContext) =>
          inventorySwitcher(titleContext, InventorySection.branches),
      body: PullRefresh(
        onRefresh: () async {
          ref.invalidate(locationsProvider);
          await ref.read(locationsProvider.future);
        },
        child: AsyncView(
          value: locations,
          onRetry: () => ref.invalidate(locationsProvider),
          data: (list) {
            if (list.isEmpty) {
              return EmptyState(
                message: l.noResults,
                icon: LucideIcons.warehouse,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.only(bottom: kNavClearance),
              itemCount: list.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                color: context.c.border,
              ),
              itemBuilder: (_, i) => _BranchRow(
                location: list[i],
                isSelected: list[i].id == selected,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BranchRow extends ConsumerWidget {
  const _BranchRow({required this.location, required this.isSelected});

  final StockLocation location;
  final bool isSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;

    final detail = [
      l.locationKindLabel(location.kind),
      if (location.isWebSource) l.webShopSource,
      l.resultCount(location.productCount),
      if (location.totalReserved > 0) '${l.reserved} ${location.totalReserved}',
    ].join('  ·  ');

    return InkWell(
      // Picking a branch here is picking it everywhere: the balances, the
      // ledger, the transfers and the counts all read the same provider.
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(selectedLocationProvider.notifier).state = isSelected
            ? null
            : location.id;
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
        child: Row(
          children: [
            Icon(
              location.kind == StockLocationKind.store
                  ? LucideIcons.store
                  : LucideIcons.warehouse,
              size: 20,
              color: isSelected ? c.primary : c.textMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          location.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: location.isActive ? c.text : c.textMuted,
                          ),
                        ),
                      ),
                      if (!location.isActive)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Icon(
                            LucideIcons.circle_pause,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${location.totalQuantity}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: c.text,
                  ),
                ),
                Text(
                  l.units,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    color: c.textMuted,
                  ),
                ),
              ],
            ),
            IconButton(
              tooltip: l.invMovements,
              onPressed: () {
                ref.read(selectedLocationProvider.notifier).state = location.id;
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MovementsScreen()),
                );
              },
              icon: Icon(LucideIcons.arrow_down_up, size: 18, color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
