import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/me.dart';
import '../../models/product.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../inventory/product_search_field.dart';
import '../../widgets/skeleton.dart';
import '../shell/app_shell.dart' show kNavClearance;
import '../dashboard/dashboard_screen.dart' show meProvider;
import 'catalog_screen.dart';
import 'product_bulk_bar.dart';
import 'product_edit_screen.dart';
import 'product_filter_sheet.dart';
import '../auth/access.dart';
import '../../widgets/press.dart';

// autoDispose: the filter holds the previous store's category and brand ids,
// which mean nothing in the next one. See the note in main.dart.
final productSearchProvider = StateProvider.autoDispose<String>((_) => '');

final productFilterProvider = StateProvider.autoDispose<ProductFilter>(
  (_) => const ProductFilter(),
);

/// Which page the catalog is on. Outside the notifier on purpose: saving a
/// product invalidates the list, and rebuilding it must not quietly carry
/// the operator from page four back to page one. A new search or filter
/// does reset it — those are a different list.
final productPageProvider = StateProvider.autoDispose<int>((_) => 1);

/// The catalog, one page at a time — a page you turn, not a list that grows.
///
/// Page one still comes from [ProductRepository.browseLive], so the tab opens
/// on yesterday's cache and refreshes under the operator's eyes. Turning a
/// page is a plain request that replaces what is on screen. A new search or
/// filter rebuilds the notifier, which is what sends it back to page one.
class ProductsController extends AsyncNotifier<List<Product>> {
  int _page = 1;

  /// How many rows page one actually came back with. The server is the one
  /// that decides the page size — some tenants cap it below what we ask for
  /// — so the full page is measured, never assumed.
  int _pageLength = 0;

  bool _hasNext = false;
  bool _turning = false;

  int get page => _page;
  bool get hasNext => _hasNext;
  bool get hasPrevious => _page > 1;
  bool get turning => _turning;

  @override
  Future<List<Product>> build() async {
    final query = ref.watch(productSearchProvider);
    final filter = ref.watch(productFilterProvider);
    final repo = ref.watch(productRepositoryProvider);

    _page = ref.read(productPageProvider);

    // Back on a page that was turned to: a plain request for it, since the
    // cached-then-fresh stream only ever serves page one.
    if (_page > 1) {
      final rows = await repo.browse(query: query, filter: filter, page: _page);

      // Page one's length is gone with the previous notifier, so assume
      // there is more until a page turn finds otherwise — goTo bounces back
      // off an empty page, which costs one request at the very end.
      _pageLength = 0;
      _hasNext = rows.isNotEmpty;

      return rows;
    }

    // browseLive answers twice when it is serving a cache — once from disk
    // and once from the network. The first answer resolves build(); the
    // second replaces the state, and both reset the paging, because a fresh
    // page one makes any page turned after it stale.
    final first = Completer<List<Product>>();
    final sub = repo
        .browseLive(query: query, filter: filter)
        .listen(
          (list) {
            _page = 1;
            _pageLength = list.length;
            // A full first page means there is probably a second one. An empty
            // or short one is the whole catalog.
            _hasNext =
                list.isNotEmpty && list.length >= ProductRepository.pageSize;

            if (first.isCompleted) {
              state = AsyncData(list);
            } else {
              first.complete(list);
            }
          },
          onError: (Object e, StackTrace st) {
            debugPrint(
              '[authdbg] products error (first=${!first.isCompleted}): $e\n${st.toString().split('\n').take(8).join('\n')}',
            );
            if (first.isCompleted) {
              state = AsyncError(e, st);
            } else {
              first.completeError(e, st);
            }
          },
        );

    ref.onDispose(sub.cancel);

    return first.future;
  }

  Future<void> nextPage() => goTo(_page + 1);

  Future<void> previousPage() => goTo(_page - 1);

  /// Fetches [page] and shows it in place of the current one. A failure
  /// leaves the operator where they were rather than on an error screen.
  Future<void> goTo(int page) async {
    if (_turning || page < 1 || page == _page) return;

    _turning = true;
    // Held so an empty page can put the operator back where they were.
    final current = state.value ?? const <Product>[];
    // The bones while the page is fetched — the rows are being replaced
    // wholesale, not refreshed, so keeping the old ones under a spinner
    // would just be the previous page pretending to be this one.
    state = const AsyncLoading<List<Product>>();

    try {
      final rows = await ref
          .read(productRepositoryProvider)
          .browse(
            query: ref.read(productSearchProvider),
            filter: ref.read(productFilterProvider),
            page: page,
          );

      // An empty page means we have walked off the end — stay where we are
      // and stop offering a next page, rather than showing a blank list.
      if (rows.isEmpty && page > _page) {
        _hasNext = false;
        state = AsyncData(current);

        return;
      }

      _page = page;
      ref.read(productPageProvider.notifier).state = page;

      if (page == 1) _pageLength = rows.length;

      // Short of a full page is the last page. `_pageLength` is page one's
      // own length, so this holds whatever size the server really uses.
      _hasNext =
          rows.isNotEmpty && rows.length >= _pageLength && _pageLength > 0;

      state = AsyncData(rows);
    } catch (e, st) {
      state = AsyncError<List<Product>>(e, st);
    } finally {
      _turning = false;
    }
  }
}

final productListProvider =
    AsyncNotifierProvider<ProductsController, List<Product>>(
      ProductsController.new,
    );

/// Thumbnails for the products on the page that have no web image at all:
/// their first staff-only stock photo, so a warehouse-only product is still
/// recognisable in the list.
///
/// One batched request per page, and only when some product is missing a
/// cover — which is how the web admin's product list does it too.
final stockPhotoCoversProvider = FutureProvider.autoDispose<Map<String, String>>(
  (ref) async {
    final products = ref.watch(productListProvider).value ?? const [];
    final missing = [
      for (final product in products)
        if ((product.coverImage ?? '').isEmpty) product.id,
    ];

    if (missing.isEmpty) return const {};

    final byProduct = await ref
        .watch(stockPhotoRepositoryProvider)
        .byProducts(missing);

    return {
      for (final entry in byProduct.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value.first.url,
    };
  },
);

class ProductsScreen extends ConsumerWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final products = ref.watch(productListProvider);
    // Watched, not read: it is autoDispose, and nothing else keeps it alive
    // — unwatched it would be collected between reads and the catalog would
    // snap back to page one.
    final page = ref.watch(productPageProvider);
    final filter = ref.watch(productFilterProvider);
    final canCreate = ref.allowed(Perm.productsCreate);
    final selection = ref.watch(productSelectionProvider);
    // Started by the button above, or by a long press on a row; Clear ends it.
    final selecting =
        ref.watch(productSelectingProvider) || selection.isNotEmpty;

    return AppScaffold(
      title: selecting ? l.bulkSelected(selection.length) : l.navProducts,
      // The title is the way into the rest of the catalog — categories, brands
      // and variant groups all hang off Products rather than earning tabs of
      // their own.
      onTitleTap: selecting ? null : showCatalogSwitcher,
      actions: [
        if (selecting)
          Builder(
            builder: (_) {
              final all = products.value ?? const <Product>[];
              // One control, both ways: once everything on the page is
              // ticked, the same button is how you untick it.
              final allPicked =
                  all.isNotEmpty &&
                  all.every((p) => selection.containsKey(p.id));

              return IconButton(
                tooltip: allPicked ? l.clearAll : l.selectAll,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  ref.read(productSelectionProvider.notifier).state = allPicked
                      ? const {}
                      : {for (final p in all) p.id: p};
                },
                icon: Icon(allPicked ? LucideIcons.list_x : LucideIcons.check_check),
              );
            },
          ),
        // The bar over the list has its own way out once something is ticked.
        if (selecting && selection.isEmpty)
          IconButton(
            tooltip: l.close,
            onPressed: ref.clearProductSelection,
            icon: const Icon(LucideIcons.x),
          ),
        if (!selecting &&
            ref.allowed(Perm.productsBulk) &&
            (products.value ?? const []).isNotEmpty)
          IconButton(
            tooltip: l.selectProducts,
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(productSelectingProvider.notifier).state = true;
            },
            icon: const Icon(LucideIcons.list_checks),
          ),
        if (canCreate && !selecting)
          IconButton(
            tooltip: l.addProduct,
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProductEditScreen()),
              );
            },
            icon: const Icon(LucideIcons.plus),
          ),
        _FilterAction(filter: filter),
        const SizedBox(width: 4),
      ],
      body: Stack(
        children: [
          Column(
            children: [
              const _SearchField(),
              if (filter.activeCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.activeFilters(filter.activeCount),
                          style: TextStyle(
                            fontSize: 13,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.read(productFilterProvider.notifier).state =
                                ProductFilter(sort: filter.sort),
                        child: Text(l.clearAll),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: PullRefresh(
                  onRefresh: () async {
                    ref.invalidate(productListProvider);
                    await ref.read(productListProvider.future);
                  },
                  child: AsyncView(
                    value: products,
                    loading: const SkeletonList(hasThumb: true),
                    onRetry: () => ref.invalidate(productListProvider),
                    data: (list) {
                      if (list.isEmpty) {
                        // An empty catalog and an empty search result need
                        // different things: the first is a store waiting to be
                        // filled, so it gets the way to fill it.
                        final isSearching =
                            ref
                                .watch(productSearchProvider)
                                .trim()
                                .isNotEmpty ||
                            filter.activeCount > 0;

                        return EmptyState(
                          message: l.noResults,
                          icon: LucideIcons.package,
                          action: canCreate && !isSearching
                              ? FilledButton.icon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const ProductEditScreen(),
                                    ),
                                  ),
                                  icon: const Icon(LucideIcons.plus, size: 18),
                                  label: Text(l.addProduct),
                                )
                              : null,
                        );
                      }

                      final pager = ref.read(productListProvider.notifier);

                      return ListView.separated(
                        // A page turn starts the new page at the top, which
                        // is the whole point of turning one.
                        key: ValueKey(page),
                        // Full-width rows, hairline between: a catalog is a list,
                        // not a feed of cards. The selection bar floats over
                        // the tail of the list, so it buys its own clearance.
                        padding: EdgeInsets.only(
                          bottom: kNavClearance + (selecting ? 76 : 0),
                        ),
                        // One extra row: the pager.
                        itemCount: list.length + 1,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 1,
                          indent: 20,
                          color: c.border,
                        ),
                        itemBuilder: (_, i) {
                          if (i == list.length) {
                            return _Pager(
                              page: page,
                              hasPrevious: page > 1,
                              hasNext: pager.hasNext,
                              busy: products.isLoading,
                              onPrevious: pager.previousPage,
                              onNext: pager.nextPage,
                            );
                          }

                          return _ProductRow(
                            product: list[i],
                            canSelect: ref.allowed(Perm.productsBulk),
                            selecting: selecting,
                            selected: selection.containsKey(list[i].id),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          // Floats over the list, clearing the nav pill — the same place the
          // web admin's bulk bar sits: over the table, not above it. It has
          // to clear the pill outright: at the old offset the two touched,
          // and the bar read as part of the nav rather than as a thing
          // sitting above it.
          Positioned(
            left: 0,
            right: 0,
            bottom: kNavClearance + 2,
            child: ProductBulkBar(
              onChanged: () => ref.invalidate(productListProvider),
            ),
          ),
        ],
      ),
    );
  }
}

/// Previous / next under the last row, with the page number between them.
/// A catalog is read a page at a time here rather than scrolled forever:
/// an operator looking for the 300th product wants to get there, not to
/// swipe past 299 of them.
class _Pager extends StatelessWidget {
  const _Pager({
    required this.page,
    required this.hasPrevious,
    required this.hasNext,
    required this.busy,
    required this.onPrevious,
    required this.onNext,
  });

  final int page;
  final bool hasPrevious;
  final bool hasNext;
  final bool busy;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;

    // Nothing to turn to in either direction: one page is the whole catalog,
    // and a dead pager under it is just furniture.
    if (!hasPrevious && !hasNext) return const SizedBox(height: 12);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: busy || !hasPrevious ? null : onPrevious,
            tooltip: l.previousPage,
            icon: const Icon(LucideIcons.chevron_left),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: busy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  )
                : Text(
                    l.pageNumber(page),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
          ),
          IconButton(
            onPressed: busy || !hasNext ? null : onNext,
            tooltip: l.nextPage,
            icon: const Icon(LucideIcons.chevron_right),
          ),
        ],
      ),
    );
  }
}

/// The catalog's search box. Its own widget, and stateful, because the query
/// is a server-side filter: writing every keystroke straight into the provider
/// fired a request per letter, so the field holds the text and only publishes
/// it once the typing stops — the same quarter second global search uses.
class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: ProductSearchField(
        onChanged: (v) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 250), () {
            if (mounted) {
              ref.read(productPageProvider.notifier).state = 1;
              ref.read(productSearchProvider.notifier).state = v;
            }
          });
        },
      ),
    );
  }
}

/// One product as a 40dp thumbnail and two lines. Half the height of the card
/// it replaced: the name gets one line instead of two, price and SKU share the
/// second, and stock sits at the right edge where it can be scanned down the
/// column.
class _ProductRow extends ConsumerWidget {
  const _ProductRow({
    required this.product,
    required this.canSelect,
    required this.selecting,
    required this.selected,
  });

  final Product product;
  final bool canSelect;

  /// True while any product is ticked: a plain tap then adds to the
  /// selection instead of opening the product.
  final bool selecting;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;

    final inactive = !product.isActive;
    final out = product.status == StockStatus.outOfStock;

    return InkWell(
      onTap: selecting
          ? () => ref.toggleProduct(product)
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProductEditScreen(productId: product.id),
              ),
            ),
      // A long press starts a selection too, the way it does in a photo
      // gallery — no mode to switch into first.
      onLongPress: canSelect
          ? () {
              HapticFeedback.selectionClick();
              ref.toggleProduct(product);
            }
          : null,
      child: Container(
        color: selected ? c.surfaceHover : null,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Row(
          children: [
            // The thumbnail becomes the tick while selecting, so the row
            // neither grows a column nor shifts sideways.
            selecting
                ? _SelectDot(selected: selected)
                : EntityThumb(
                    path: (product.coverImage ?? '').isNotEmpty
                        ? product.coverImage
                        : ref.watch(stockPhotoCoversProvider).value?[product.id],
                    size: 40,
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  // Price cluster and SKU both shrink before anything clips:
                  // a sale price, its struck-through original and a long SKU
                  // together overflowed a 360dp row.
                  Row(
                    children: [
                      Flexible(
                        child: ProductPriceText(
                          // The price is what a row is scanned for, so on the
                          // list it outsizes the SKU beside it rather than
                          // sharing its weight.
                          price: product.price,
                          discountPrice: product.discountPrice,
                          fontSize: 15,
                        ),
                      ),
                      if (product.sku != null) ...[
                        Text(
                          '  ·  ',
                          style: TextStyle(fontSize: 12, color: c.textDisabled),
                        ),
                        Flexible(
                          child: Text(
                            product.sku!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Only the states worth acting on get words. A product that is
            // live and in stock is the normal case, so it says nothing and
            // just shows what is on hand.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 92),
              child: inactive || out
                  ? _Tag(
                      // Out of stock and still selling is not sold out — it is
                      // a pre-order, which is what the storefront shows the
                      // shopper, so it is what the operator should read here.
                      label: inactive
                          ? l.visibility
                          : (product.continueSellingWhenOutOfStock
                                ? l.preOrder
                                : l.outOfStock),
                      color: inactive
                          ? c.textMuted
                          : (product.continueSellingWhenOutOfStock
                                ? c.info
                                : c.error),
                    )
                  : Text(
                      product.stockQuantity == null
                          ? ''
                          : '${product.stockQuantity}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tick that stands in for the thumbnail while a selection is running.
/// Same 40dp box, so nothing in the row moves when selection starts.
class _SelectDot extends StatelessWidget {
  const _SelectDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? c.primary : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? c.primary : c.borderStrong,
          width: 1.5,
        ),
      ),
      child: Icon(
        LucideIcons.check,
        size: 20,
        color: selected ? c.primaryForeground : c.textDisabled,
      ),
    );
  }
}

/// Same flat treatment as [StatusBadge] — dot plus label, no capsule.
class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Filter button with a count badge — the only app-bar affordance, so the
/// screen stays one search field plus one control.
class _FilterAction extends ConsumerWidget {
  const _FilterAction({required this.filter});

  final ProductFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final count = filter.activeCount;

    return IconButton(
      tooltip: context.l.filters,
      onPressed: () async {
        final next = await showProductFilterSheet(context, current: filter);

        if (next != null) {
          ref.read(productPageProvider.notifier).state = 1;
          ref.read(productFilterProvider.notifier).state = next;
        }
      },
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: c.primary,
        textColor: c.primaryForeground,
        child: const Icon(LucideIcons.sliders_horizontal),
      ),
    );
  }
}

/// The sections behind the Products title — a menu that drops from the title
/// itself rather than a sheet from the bottom, because the title is what it
/// belongs to. Products is listed but inert: it says where you are, the way
/// the web admin's catalog menu does.
Future<void> showCatalogSwitcher(BuildContext titleContext) async {
  final l = titleContext.l;
  final c = titleContext.c;
  final me = ProviderScope.containerOf(titleContext).read(meProvider).value;
  final box = titleContext.findRenderObject() as RenderBox?;
  final overlay =
      Navigator.of(titleContext).overlay!.context.findRenderObject()
          as RenderBox;

  if (box == null) return;

  // Anchored to the title's left edge and hung just under it.
  final origin = box.localToGlobal(
    Offset(0, box.size.height + 6),
    ancestor: overlay,
  );

  final kind = await showMenu<CatalogKind>(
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
      PopupMenuItem(
        enabled: false,
        height: 44,
        child: _MenuRow(
          icon: LucideIcons.package,
          label: l.navProducts,
          selected: true,
        ),
      ),
      for (final kind in CatalogKind.values)
        if (me?.can(Perm.catalog(kind.name, 'view')) ?? false)
        PopupMenuItem(
          value: kind,
          height: 44,
          child: _MenuRow(icon: kind.icon, label: kind.title(l)),
        ),
    ],
  );

  if (kind == null || !titleContext.mounted) return;

  await Navigator.of(
    titleContext,
  ).push(MaterialPageRoute(builder: (_) => CatalogScreen(kind: kind)));
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.selected = false,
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
        Icon(icon, size: 19, color: tint),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? c.primary : c.text,
            ),
          ),
        ),
        if (selected) Icon(LucideIcons.check, size: 18, color: c.primary),
      ],
    );
  }
}
