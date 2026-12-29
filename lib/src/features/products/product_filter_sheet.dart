import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/product.dart';
import '../../widgets/common.dart' show TreeTwisty;
import '../../widgets/filter_sheet.dart';
import '../../widgets/sheet.dart';

/// Opens the filter sheet and returns the filter the operator settled on, or
/// null if they backed out.
Future<ProductFilter?> showProductFilterSheet(
  BuildContext context, {
  required ProductFilter current,
}) {
  return showKomeroSheet<ProductFilter>(
    context,
    title: context.l.filters,
    builder: (_) => _FilterBody(initial: current),
  );
}

/// Holds the in-progress filter so the body and the pinned actions agree.
///
/// Every group is a collapsed row that says what it is currently filtering
/// by, and opens to the controls for it. A store with sixty categories used
/// to open this sheet on sixty chips, which buried the four other groups and
/// made the whole thing one long scroll. Now the sheet is six lines until you
/// open one, and the two long lists are searchable trees rather than chip
/// walls.
class _FilterBody extends ConsumerStatefulWidget {
  const _FilterBody({required this.initial});

  final ProductFilter initial;

  @override
  ConsumerState<_FilterBody> createState() => _FilterBodyState();
}

enum _Group { sort, category, brand, price, discount, stock, status }

class _FilterBodyState extends ConsumerState<_FilterBody> {
  late ProductFilter _draft = widget.initial;

  /// One group open at a time: the sheet is a column on a phone, and two
  /// open trees in it is a scroll nobody can hold in their head.
  _Group? _open;

  late final _min = TextEditingController(
    text: widget.initial.minPrice?.toString() ?? '',
  );
  late final _max = TextEditingController(
    text: widget.initial.maxPrice?.toString() ?? '',
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _set(ProductFilter next) => setState(() => _draft = next);

  void _toggle(_Group group) =>
      setState(() => _open = _open == group ? null : group);

  List<String> _withToggled(List<String> ids, String id) {
    final next = [...ids];

    if (!next.remove(id)) next.add(id);

    return next;
  }

  /// What the collapsed price row shows. Null reads as "anything".
  String? get _priceSummary {
    final min = _draft.minPrice;
    final max = _draft.maxPrice;

    if (min == null && max == null) return null;
    if (max == null) return '>= $min';
    if (min == null) return '<= $max';

    return '$min - $max';
  }

  String _sortLabel(L l, ProductSort sort) => switch (sort) {
    ProductSort.nameAsc => l.sortNameAsc,
    ProductSort.priceLow => l.sortPriceLow,
    ProductSort.priceHigh => l.sortPriceHigh,
    ProductSort.newest => l.sortNewest,
  };

  String? _namesOf(List<NamedRef> all, List<String> ids) {
    if (ids.isEmpty) return null;

    final picked = [
      for (final item in all)
        if (ids.contains(item.id)) item.name,
    ];

    // Two names fit on the row; past that the count says more than a
    // truncated list of them would.
    return picked.length <= 2
        ? picked.join(', ')
        : context.l.bulkSelected(picked.length);
  }

  String? _statusSummary(L l) {
    final on = [
      if (_draft.isNewArrival == true) l.onlyNewArrivals,
      if (_draft.isDiscounted == true) l.onlyDiscounted,
      if (_draft.isLiquidated == true) l.onlyLiquidated,
    ];

    return on.isEmpty ? null : on.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final categories =
        ref.watch(categoriesProvider).value ?? const <NamedRef>[];
    final brands = ref.watch(brandsProvider).value ?? const <NamedRef>[];
    final active = _draft.activeCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active > 0)
          Row(
            children: [
              Expanded(
                child: Text(
                  l.activeFilters(active),
                  style: TextStyle(fontSize: 13, color: c.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () {
                  _min.clear();
                  _max.clear();
                  _set(ProductFilter(sort: _draft.sort));
                },
                child: Text(l.clearAll),
              ),
            ],
          ),

        FilterRow(
          icon: LucideIcons.arrow_up_down,
          label: l.sortBy,
          value: _sortLabel(l, _draft.sort),
          isOpen: _open == _Group.sort,
          onTap: () => _toggle(_Group.sort),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sort in ProductSort.values)
                ChoiceChip(
                  label: Text(_sortLabel(l, sort)),
                  selected: _draft.sort == sort,
                  showCheckmark: false,
                  onSelected: (_) => _set(_draft.copyWith(sort: sort)),
                ),
            ],
          ),
        ),

        // The two long ones. A tree, not a chip wall: a category means
        // something only next to its parent, and sixty of them need a search
        // box more than they need to be on screen all at once.
        if (categories.isNotEmpty)
          FilterRow(
            icon: LucideIcons.layout_grid,
            label: l.category,
            value: _namesOf(categories, _draft.categoryIds),
            isOpen: _open == _Group.category,
            onTap: () => _toggle(_Group.category),
            child: TreePicker(
              items: categories,
              selected: _draft.categoryIds,
              onToggle: (id) => _set(
                _draft.copyWith(
                  categoryIds: _withToggled(_draft.categoryIds, id),
                ),
              ),
              onClear: () => _set(_draft.copyWith(categoryIds: const [])),
            ),
          ),

        if (brands.isNotEmpty)
          FilterRow(
            icon: LucideIcons.tag,
            label: l.brand,
            value: _namesOf(brands, _draft.brandIds),
            isOpen: _open == _Group.brand,
            onTap: () => _toggle(_Group.brand),
            child: TreePicker(
              items: brands,
              selected: _draft.brandIds,
              onToggle: (id) => _set(
                _draft.copyWith(brandIds: _withToggled(_draft.brandIds, id)),
              ),
              onClear: () => _set(_draft.copyWith(brandIds: const [])),
            ),
          ),

        // The filtering endpoint has taken a price range all along; nothing
        // on the phone ever sent one.
        FilterRow(
          icon: LucideIcons.banknote,
          label: l.priceRange,
          value: _priceSummary,
          isOpen: _open == _Group.price,
          onTap: () => _toggle(_Group.price),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: l.priceMin),
                  onChanged: (v) {
                    final value = num.tryParse(v.trim());

                    _set(
                      value == null
                          ? _draft.copyWith(clearMinPrice: true)
                          : _draft.copyWith(minPrice: value),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: l.priceMax),
                  onChanged: (v) {
                    final value = num.tryParse(v.trim());

                    _set(
                      value == null
                          ? _draft.copyWith(clearMaxPrice: true)
                          : _draft.copyWith(maxPrice: value),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        DiscountFilterRow(
          range: _draft.discount,
          isOpen: _open == _Group.discount,
          onTap: () => _toggle(_Group.discount),
          onChanged: (range) => _set(
            _draft.copyWith(discount: range, clearDiscount: range == null),
          ),
        ),

        FilterRow(
          icon: LucideIcons.package,
          label: l.stockStatus,
          value: switch (_draft.stockStatus) {
            StockStatus.inStock => l.inStock,
            StockStatus.outOfStock => l.outOfStock,
            _ => null,
          },
          isOpen: _open == _Group.stock,
          onTap: () => _toggle(_Group.stock),
          child: Wrap(
            spacing: 8,
            children: [
              for (final status in [
                StockStatus.inStock,
                StockStatus.outOfStock,
              ])
                FilterChip(
                  label: Text(
                    status == StockStatus.inStock ? l.inStock : l.outOfStock,
                  ),
                  selected: _draft.stockStatus == status,
                  showCheckmark: false,
                  onSelected: (on) => _set(
                    on
                        ? _draft.copyWith(stockStatus: status)
                        : _draft.copyWith(clearStockStatus: true),
                  ),
                ),
            ],
          ),
        ),

        // Three independent switches, not three radio buttons wearing chips:
        // "new and discounted" is a question worth being able to ask, and
        // turning one off used to turn the other two off with it.
        FilterRow(
          icon: LucideIcons.badge_percent,
          label: l.promoFlags,
          value: _statusSummary(l),
          isOpen: _open == _Group.status,
          onTap: () => _toggle(_Group.status),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: Text(l.onlyNewArrivals),
                selected: _draft.isNewArrival == true,
                showCheckmark: false,
                onSelected: (on) => _set(
                  on
                      ? _draft.copyWith(isNewArrival: true)
                      : _draft.copyWith(clearNewArrival: true),
                ),
              ),
              FilterChip(
                label: Text(l.onlyDiscounted),
                selected: _draft.isDiscounted == true,
                showCheckmark: false,
                onSelected: (on) => _set(
                  on
                      ? _draft.copyWith(isDiscounted: true)
                      : _draft.copyWith(clearDiscounted: true),
                ),
              ),
              FilterChip(
                label: Text(l.onlyLiquidated),
                selected: _draft.isLiquidated == true,
                showCheckmark: false,
                onSelected: (on) => _set(
                  on
                      ? _draft.copyWith(isLiquidated: true)
                      : _draft.copyWith(clearLiquidated: true),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        Text(
          l.filterSearchNote,
          style: TextStyle(fontSize: 12, color: c.textMuted),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(context, _draft),
          child: Text(l.showResults),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// A searchable, multi-select tree for the two groups that can run to dozens
/// of entries. Capped in height, so opening it never pushes Show results off
/// the screen.
class TreePicker extends StatefulWidget {
  const TreePicker({
    super.key,
    required this.items,
    required this.selected,
    required this.onToggle,
    required this.onClear,
  });

  final List<NamedRef> items;
  final List<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onClear;

  @override
  State<TreePicker> createState() => _TreePickerState();
}

class _TreePickerState extends State<TreePicker> {
  String _query = '';
  final _collapsed = <String>{};

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final query = _query.trim().toLowerCase();

    // Searching flattens the tree, otherwise a match under an unmatched
    // parent would be unreachable.
    final rows = query.isEmpty
        ? orderAsTree(
            widget.items,
            idOf: (item) => item.id,
            parentOf: (item) => item.parentId,
            collapsed: _collapsed,
          )
        : [
            for (final item in widget.items)
              if (item.name.toLowerCase().contains(query))
                (item: item, depth: 0, hasChildren: false),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.search,
                  prefixIcon: const Icon(LucideIcons.search, size: 20),
                ),
              ),
            ),
            if (widget.selected.isNotEmpty)
              TextButton(onPressed: widget.onClear, child: Text(l.clearAll)),
          ],
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          // Five or six rows: enough to see the shape of the tree, short
          // enough that Show results stays in reach.
          constraints: const BoxConstraints(maxHeight: 232),
          child: rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    l.noResults,
                    style: TextStyle(fontSize: 14, color: c.textMuted),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final row = rows[i];
                    final isSelected = widget.selected.contains(row.item.id);

                    return InkWell(
                      onTap: () => widget.onToggle(row.item.id),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(row.depth * 16, 2, 0, 2),
                        child: Row(
                          children: [
                            TreeTwisty(
                              hasChildren: row.hasChildren,
                              isExpanded: !_collapsed.contains(row.item.id),
                              onToggle: row.hasChildren
                                  ? () => setState(() {
                                      if (!_collapsed.remove(row.item.id)) {
                                        _collapsed.add(row.item.id);
                                      }
                                    })
                                  : null,
                            ),
                            SizedBox(
                              width: 34,
                              child: Checkbox(
                                visualDensity: VisualDensity.compact,
                                value: isSelected,
                                onChanged: (_) => widget.onToggle(row.item.id),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                row.item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
