import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/theme/tokens.dart';
import '../../core/prefs.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/excel.dart';
import '../../models/inventory.dart';
import '../../models/order.dart' show Paged;
import '../../models/me.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import 'branches_screen.dart';
import 'counts_screen.dart';
import 'excel_button.dart';
import 'location_chip.dart';
import 'movements_screen.dart';
import 'paged_list.dart';
import 'product_search_field.dart';
import 'product_stock_sheet.dart';
import 'stock_filter_sheet.dart';
import 'transfers_screen.dart';
import '../auth/access.dart';
import '../../widgets/product_thumb.dart';

enum StockFilter {
  all(StockStatusFilter.all),
  low(StockStatusFilter.low),
  out(StockStatusFilter.out);

  const StockFilter(this.status);

  /// The server does the filtering — a phone cannot hold a 5000-product
  /// catalogue to filter it locally, and the old screen only ever filtered
  /// the page it had.
  final StockStatusFilter status;
}

// autoDispose so the filter, and the store-specific location id below,
// reset when the shell unmounts on sign-out — they must not carry over into
// the next store, whose locations are different rows entirely.
final stockFilterProvider = StateProvider.autoDispose((_) => StockFilter.all);

/// Brand, category, quantity and the rest, from the filter sheet.
final stockListFilterProvider = StateProvider.autoDispose<StockListFilter>(
  (_) => const StockListFilter(),
);

/// The branch every inventory screen is looking at. null = every location
/// pooled, which is also what the pre-locations API returns.
final selectedLocationProvider = StateProvider.autoDispose<String?>(
  (_) => null,
);

final locationsProvider = StreamProvider(
  (ref) => ref.watch(locationRepositoryProvider).listLive(),
);

/// Where a transfer may go: every branch, also ones the user does not work with.
final transferDestinationsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(locationRepositoryProvider).destinations(),
);

/// Bumped by anything that writes a stock number — an adjustment, a scan, a
/// transfer, an applied count, the offline queue draining. The balances list
/// watches it and starts its paging again, which is what `invalidate` used to
/// do for the stream this replaced.
///
/// Not autoDispose: the writers are screens pushed over the tab, and a counter
/// that resets itself while nobody watches would swallow the refresh.
final stockReloadProvider = StateProvider((_) => 0);

void reloadStock(WidgetRef ref) =>
    ref.read(stockReloadProvider.notifier).state++;

final stockSearchProvider = StateProvider.autoDispose<String>((_) => '');

/// The parts of inventory, as the web admin's tabs — but a phone has no room
/// for a tab bar on top of filters, so they hang off the page name the way
/// the catalog sections hang off Products.
enum InventorySection {
  balances,
  movements,
  transfers,
  counts,
  branches;

  String title(L l) => switch (this) {
    InventorySection.balances => l.invBalances,
    InventorySection.movements => l.invMovements,
    InventorySection.transfers => l.invTransfers,
    InventorySection.counts => l.invCounts,
    InventorySection.branches => l.invBranches,
  };

  String get permission => switch (this) {
    InventorySection.balances => Perm.inventoryView,
    InventorySection.movements => Perm.inventoryMovements,
    InventorySection.transfers => Perm.inventoryTransfer,
    InventorySection.counts => Perm.inventoryCount,
    InventorySection.branches => Perm.inventoryLocations,
  };

  /// Transfers can be read with the right to see stock, too.
  bool openTo(Me me) =>
      me.can(permission) ||
      (this == InventorySection.transfers && me.can(Perm.inventoryView));

  IconData get icon => switch (this) {
    InventorySection.balances => LucideIcons.package,
    InventorySection.movements => LucideIcons.arrow_down_up,
    InventorySection.transfers => LucideIcons.truck,
    InventorySection.counts => LucideIcons.clipboard_list,
    InventorySection.branches => LucideIcons.warehouse,
  };
}

/// Hangs the section list under the page name. [current] is the section the
/// caller is already showing, which is marked and does nothing when tapped.
///
/// Every section but balances is a pushed screen, so Back always returns to
/// the tab — one level deep, never a stack of sections on top of each other.
Future<void> inventorySwitcher(
  BuildContext titleContext,
  InventorySection current,
) async {
  final l = titleContext.l;
  final c = titleContext.c;
  final me = ProviderScope.containerOf(titleContext).read(meProvider).value;
  final box = titleContext.findRenderObject() as RenderBox?;
  final overlay =
      Navigator.of(titleContext).overlay!.context.findRenderObject()
          as RenderBox;

  if (box == null) return;

  final origin = box.localToGlobal(
    Offset(0, box.size.height + 6),
    ancestor: overlay,
  );

  final picked = await showMenu<InventorySection>(
    context: titleContext,
    color: c.card,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    ),
    position: RelativeRect.fromLTRB(
      origin.dx,
      origin.dy,
      overlay.size.width - origin.dx - 240,
      0,
    ),
    constraints: const BoxConstraints(minWidth: 220),
    items: [
      for (final section in InventorySection.values)
        if (me != null && section.openTo(me))
        PopupMenuItem(
          value: section,
          enabled: section != current,
          height: 44,
          child: _SwitcherRow(
            icon: section.icon,
            label: section.title(l),
            selected: section == current,
          ),
        ),
    ],
  );

  if (picked == null || picked == current || !titleContext.mounted) return;

  final navigator = Navigator.of(titleContext);

  // Balances is the tab itself: coming back to it means unwinding, not
  // pushing a second copy of it under the first.
  if (picked == InventorySection.balances) {
    navigator.popUntil((route) => route.isFirst);

    return;
  }

  if (current != InventorySection.balances) navigator.pop();

  await navigator.push(
    MaterialPageRoute(
      builder: (_) => switch (picked) {
        InventorySection.movements => const MovementsScreen(),
        InventorySection.transfers => const TransfersScreen(),
        InventorySection.counts => const CountsScreen(),
        InventorySection.branches => const BranchesScreen(),
        InventorySection.balances => const SizedBox.shrink(),
      },
    ),
  );
}

class _SwitcherRow extends StatelessWidget {
  const _SwitcherRow({
    required this.icon,
    required this.label,
    required this.selected,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tint = selected ? c.primary : c.textSecondary;

    return Row(
      children: [
        Icon(icon, size: 18, color: tint),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.primary : c.text,
            ),
          ),
        ),
        if (selected) Icon(LucideIcons.check, size: 16, color: c.primary),
      ],
    );
  }
}

/// Balances: what each product has where, which is the screen an operator
/// opens first and the one the rest of inventory hangs off.
///
/// Reads the web admin's stock table (`api/admin/stock-locations/stock`), not
/// the pooled `Stock/get-all-stocks` it used to: that one answers numbers and
/// nothing else, and a shelf is found by its picture long before it is found
/// by its name. The same read brings the SKU and the per-branch cells, so a
/// row can say "8 · Main warehouse" without a second request per product.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  Timer? _debounce;

  /// By product id. The stock table carries no prices, so they are read for
  /// each page after it lands and never hold the numbers up.
  final _prices = <String, ({num price, num? discount})>{};

  Future<Paged<StockOverviewRow>> _withPrices(
    Future<Paged<StockOverviewRow>> page,
  ) async {
    final rows = await page;

    unawaited(_loadPrices([for (final row in rows.data) row.productId]));

    return rows;
  }

  Future<void> _loadPrices(List<String> ids) async {
    if (ids.isEmpty || !mounted) return;

    try {
      final products = await ref.read(productRepositoryProvider).byIds(ids);

      if (!mounted) return;

      setState(() {
        for (final p in products) {
          _prices[p.id] = (price: p.price, discount: p.discountPrice);
        }
      });
    } catch (_) {
      // The list is about stock; without prices it still answers that.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// The search is the server's now, so a keystroke is a request. Waiting out
  /// the typing is the difference between one request and eleven.
  void _search(String term) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) ref.read(stockSearchProvider.notifier).state = term.trim();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final filter = ref.watch(stockFilterProvider);
    final query = ref.watch(stockSearchProvider);
    final detail = ref.watch(stockListFilterProvider);
    final lowStock = ref.watch(prefsProvider.select((p) => p.lowStock));
    final locationId = ref.watch(selectedLocationProvider);
    final reload = ref.watch(stockReloadProvider);
    final repo = ref.watch(inventoryRepositoryProvider);

    return AppScaffold(
      title: l.inventory,
      onTitleTap: (titleContext) =>
          inventorySwitcher(titleContext, InventorySection.balances),
      actions: [
        if (ref.allowed(Perm.inventoryCount))
        IconButton(
          tooltip: l.invCounts,
          onPressed: () {
            HapticFeedback.lightImpact();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const CountsScreen()));
          },
          icon: const Icon(LucideIcons.clipboard_list),
        ),
        // Gone while the filter is one the export cannot repeat: a file with
        // more in it than the list shows is worse than no button.
        if (ref.allowed(Perm.inventoryExport) && detail.serverCanAnswer)
        InventoryExcelButton(
          entity: InventoryExcel.stock,
          request: () => {
            if (query.isNotEmpty) 'search': query,
            'locationId': locationId,
            'categoryId': ?detail.categoryIds.firstOrNull,
            'brandId': ?detail.brandIds.firstOrNull,
            'status': filter.status.wire,
            if (filter == StockFilter.low)
              'threshold': lowStock,
          },
        ),
        if (ref.allowed(Perm.inventoryTransfer))
        IconButton(
          tooltip: l.transferStock,
          onPressed: () {
            HapticFeedback.lightImpact();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const TransfersScreen()));
          },
          icon: const Icon(LucideIcons.truck),
        ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(
              children: [
                Expanded(child: ProductSearchField(onChanged: _search)),
                IconButton(
                  tooltip: l.filters,
                  onPressed: () async {
                    final next = await showStockFilterSheet(
                      context,
                      current: detail,
                    );

                    if (next != null && mounted) {
                      ref.read(stockListFilterProvider.notifier).state = next;
                    }
                  },
                  icon: Badge(
                    isLabelVisible: detail.activeCount > 0,
                    label: Text('${detail.activeCount}'),
                    backgroundColor: context.c.primary,
                    textColor: context.c.primaryForeground,
                    child: const Icon(LucideIcons.sliders_horizontal),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FilterBar(
            // Short words: three Georgian phrases plus a branch pill do not
            // fit one phone-wide control, and "მთელი მარაგი" says no more
            // than "ყველა" does above a list of stock.
            labels: [l.all, l.lowStockShort, l.outOfStock],
            selected: filter.index,
            onSelect: (i) => ref.read(stockFilterProvider.notifier).state =
                StockFilter.values[i],
          ),
          if (detail.activeCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.activeFilters(detail.activeCount),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.c.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(stockListFilterProvider.notifier).state =
                            StockListFilter(sort: detail.sort),
                    child: Text(l.clearAll),
                  ),
                ],
              ),
            )
          else
            const SizedBox(height: 8),
          Expanded(
            child: PagedList<StockOverviewRow>(
              // The filters are the identity of the list: change one and the
              // paging starts again rather than appending to the old rows.
              // The low line only changes which rows come back for "low".
              key: ValueKey('$query|${filter.name}|${filter == StockFilter.low ? lowStock : ''}|$locationId|${detail.key}|$reload'),
              fetch: (page) => _withPrices(
                repo.stockOverview(
                  search: query,
                  locationId: locationId,
                  status: filter.status,
                  filter: detail,
                  lowStock: lowStock,
                  page: page,
                ),
              ),
              emptyMessage: l.noResults,
              emptyIcon: LucideIcons.package,
              separator: (context) => Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                color: context.c.border,
              ),
              itemBuilder: (context, row) => _StockRow(
                row: row,
                locationId: locationId,
                lowStock: lowStock,
                price: _prices[row.productId],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One product as a line of table: its picture, its name and where the units
/// sit on the left; the number on the right, coloured only when the number is
/// the problem.
///
/// With a branch picked the row is about that branch, with none picked it is
/// the pooled total. The branch names are deliberately not on the line: shops
/// name their branches with long codes, so they only ever truncated — the
/// per-branch split is a tap away in the stock sheet.
class _StockRow extends StatelessWidget {
  const _StockRow({
    required this.row,
    required this.locationId,
    required this.lowStock,
    required this.price,
  });

  final StockOverviewRow row;
  final String? locationId;
  final int lowStock;

  /// Null until the page's prices land.
  final ({num price, num? discount})? price;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final cell = locationId == null ? null : row.cellAt(locationId!);
    final available = cell?.available ?? row.available;
    final reserved = cell?.reserved ?? row.reserved;

    final isOut = available <= 0;
    final isLow = !isOut && available <= lowStock;
    final colour = isOut ? c.error : (isLow ? c.warning : c.text);

    // Reserved is only worth saying when something is actually promised away.
    final detail = [
      if ((row.sku ?? '').isNotEmpty) row.sku!,
      if (reserved > 0) '${l.reserved} $reserved',
    ].join('  ·  ');

    return InkWell(
      // Tapping a row opens what that product has where, with the ledger and
      // the adjust control behind it — reading comes before writing, and the
      // row used to go straight to a write.
      onTap: () => showProductStockSheet(
        context,
        productId: row.productId,
        productName: row.name,
        sku: row.sku,
        price: price?.price,
        discountPrice: price?.discount,
        image: row.image,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
        child: Row(
          children: [
            ProductThumb(
              productId: row.productId,
              path: row.image,
              size: 44,
              zoomable: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      color: row.isActive ? c.text : c.textMuted,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  // Fixed height, so the list does not jump when prices land.
                  SizedBox(
                    height: 20,
                    child: switch (price) {
                      final p? => ProductPriceText(
                        price: p.price,
                        discountPrice: p.discount,
                        fontSize: 14,
                      ),
                      null => null,
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$available',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: colour,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOut ? l.outOfStock : (isLow ? l.lowStock : l.inStock),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: isOut || isLow
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: isOut || isLow ? colour : c.textMuted,
                  ),
                ),
              ],
            ),
            Icon(LucideIcons.chevron_right, size: 18, color: c.textDisabled),
          ],
        ),
      ),
    );
  }
}
