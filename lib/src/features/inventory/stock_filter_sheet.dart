import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prefs.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../models/product.dart';
import '../../widgets/filter_sheet.dart';
import '../../widgets/sheet.dart';
import '../products/product_filter_sheet.dart' show TreePicker;

/// The balances list's detailed filter, built like the products one. The
/// branch and the low/out status stay on the screen itself and combine with
/// this. Null when the operator backed out.
///
/// [quantityLabel] says whose units are filtered when it is not the branch the
/// screen is on; the phone's low-stock line has no part in such a list.
Future<StockListFilter?> showStockFilterSheet(
  BuildContext context, {
  required StockListFilter current,
  String? quantityLabel,
}) => showKomeroSheet<StockListFilter>(
  context,
  title: context.l.filters,
  builder: (_) => _StockFilterBody(initial: current, quantityLabel: quantityLabel),
);

enum _Group { sort, category, brand, quantity, discount, status, low }

/// The ranges asked for most, one tap each.
const _ranges = <(String, int?, int?)>[
  ('0', null, 0),
  ('1-10', 1, 10),
  ('11-50', 11, 50),
  ('51+', 51, null),
];

class _StockFilterBody extends ConsumerStatefulWidget {
  const _StockFilterBody({required this.initial, this.quantityLabel});

  final StockListFilter initial;
  final String? quantityLabel;

  @override
  ConsumerState<_StockFilterBody> createState() => _StockFilterBodyState();
}

class _StockFilterBodyState extends ConsumerState<_StockFilterBody> {
  late StockListSort _sort = widget.initial.sort;
  late List<String> _categories = [...widget.initial.categoryIds];
  late List<String> _brands = [...widget.initial.brandIds];
  late bool _reserved = widget.initial.reservedOnly;
  late bool _noPhoto = widget.initial.noPhotoOnly;
  late bool? _active = widget.initial.isActive;
  late DiscountRange? _discount = widget.initial.discount;
  late final _min = TextEditingController(
    text: widget.initial.minQuantity?.toString() ?? '',
  );
  late final _max = TextEditingController(
    text: widget.initial.maxQuantity?.toString() ?? '',
  );
  late final _low = TextEditingController(
    text: '${ref.read(prefsProvider).lowStock}',
  );
  _Group? _open;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _low.dispose();
    super.dispose();
  }

  StockListFilter get _draft => StockListFilter(
    sort: _sort,
    categoryIds: _categories,
    brandIds: _brands,
    minQuantity: int.tryParse(_min.text),
    maxQuantity: int.tryParse(_max.text),
    reservedOnly: _reserved,
    noPhotoOnly: _noPhoto,
    isActive: _active,
    discount: _discount,
  );

  /// Null for an empty box or 0, which would leave nothing to call low.
  int? get _lowUnits {
    final units = int.tryParse(_low.text);

    return units == null || units < 1 ? null : units;
  }

  /// The low line is a setting, not part of the filter: it is kept on the
  /// phone, colours the list and is left alone by "clear all".
  void _apply() {
    final units = _lowUnits;

    if (units != null && units != ref.read(prefsProvider).lowStock) {
      ref.read(prefsProvider.notifier).setLowStock(units);
    }

    Navigator.pop(context, _draft);
  }

  void _clear() => setState(() {
    _categories = [];
    _brands = [];
    _min.clear();
    _max.clear();
    _reserved = false;
    _noPhoto = false;
    _active = null;
    _discount = null;
  });

  void _toggle(_Group group) =>
      setState(() => _open = _open == group ? null : group);

  void _flip(List<String> ids, String id) => setState(() {
    if (!ids.remove(id)) ids.add(id);
  });

  String _sortLabel(L l, StockListSort sort) => switch (sort) {
    StockListSort.name => l.sortNameAsc,
    StockListSort.most => l.sortQuantityMost,
    StockListSort.least => l.sortQuantityLeast,
  };

  String? _namesOf(List<NamedRef> all, List<String> ids) {
    if (ids.isEmpty) return null;
    if (ids.length > 2) return context.l.bulkSelected(ids.length);

    return [
      for (final item in all)
        if (ids.contains(item.id)) item.name,
    ].join(', ');
  }

  String? get _quantitySummary {
    final min = int.tryParse(_min.text);
    final max = int.tryParse(_max.text);

    if (min == null && max == null) return null;
    if (max == null) return '>= $min';
    if (min == null) return '<= $max';

    return '$min - $max';
  }

  Widget _numberField(TextEditingController controller, String label) =>
      Expanded(
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => setState(() {}),
        ),
      );

  Widget _chip(String label, bool on, VoidCallback onTap) => FilterChip(
    label: Text(label),
    selected: on,
    showCheckmark: false,
    onSelected: (_) => setState(onTap),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final categories =
        ref.watch(categoriesProvider).value ?? const <NamedRef>[];
    final brands = ref.watch(brandsProvider).value ?? const <NamedRef>[];
    final draft = _draft;

    final status = [
      if (_reserved) l.filterReserved,
      if (_noPhoto) l.filterNoPhoto,
      if (_active == true) l.filterActive,
      if (_active == false) l.filterInactive,
    ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft.activeCount > 0)
          Row(
            children: [
              Expanded(
                child: Text(
                  l.activeFilters(draft.activeCount),
                  style: TextStyle(
                    fontSize: 13,
                    color: context.c.textSecondary,
                  ),
                ),
              ),
              TextButton(onPressed: _clear, child: Text(l.clearAll)),
            ],
          ),
        FilterRow(
          icon: LucideIcons.hash,
          label: widget.quantityLabel ?? l.transferQuantity,
          value: _quantitySummary,
          isOpen: _open == _Group.quantity,
          onTap: () => _toggle(_Group.quantity),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, min, max) in _ranges)
                    _chip(
                      label,
                      draft.minQuantity == min && draft.maxQuantity == max,
                      () {
                        final on =
                            draft.minQuantity == min &&
                            draft.maxQuantity == max;
                        _min.text = on ? '' : '${min ?? ''}';
                        _max.text = on ? '' : '${max ?? ''}';
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _numberField(_min, l.priceMin),
                  const SizedBox(width: 12),
                  _numberField(_max, l.priceMax),
                ],
              ),
            ],
          ),
        ),
        DiscountFilterRow(
          range: _discount,
          isOpen: _open == _Group.discount,
          onTap: () => _toggle(_Group.discount),
          onChanged: (range) => setState(() => _discount = range),
        ),
        if (brands.isNotEmpty)
          FilterRow(
            icon: LucideIcons.tag,
            label: l.brand,
            value: _namesOf(brands, _brands),
            isOpen: _open == _Group.brand,
            onTap: () => _toggle(_Group.brand),
            child: TreePicker(
              items: brands,
              selected: _brands,
              onToggle: (id) => _flip(_brands, id),
              onClear: () => setState(() => _brands = []),
            ),
          ),
        if (categories.isNotEmpty)
          FilterRow(
            icon: LucideIcons.layout_grid,
            label: l.category,
            value: _namesOf(categories, _categories),
            isOpen: _open == _Group.category,
            onTap: () => _toggle(_Group.category),
            child: TreePicker(
              items: categories,
              selected: _categories,
              onToggle: (id) => _flip(_categories, id),
              onClear: () => setState(() => _categories = []),
            ),
          ),
        FilterRow(
          icon: LucideIcons.sliders_horizontal,
          label: l.status,
          value: status.isEmpty ? null : status,
          isOpen: _open == _Group.status,
          onTap: () => _toggle(_Group.status),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(l.filterReserved, _reserved, () => _reserved = !_reserved),
              _chip(l.filterNoPhoto, _noPhoto, () => _noPhoto = !_noPhoto),
              _chip(
                l.filterActive,
                _active == true,
                () => _active = _active == true ? null : true,
              ),
              _chip(
                l.filterInactive,
                _active == false,
                () => _active = _active == false ? null : false,
              ),
            ],
          ),
        ),
        FilterRow(
          icon: LucideIcons.arrow_up_down,
          label: l.sortBy,
          value: _sortLabel(l, _sort),
          isOpen: _open == _Group.sort,
          onTap: () => _toggle(_Group.sort),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sort in StockListSort.values)
                _chip(_sortLabel(l, sort), _sort == sort, () => _sort = sort),
            ],
          ),
        ),
        if (widget.quantityLabel == null)
        FilterRow(
          icon: LucideIcons.triangle_exclamation_point,
          label: l.lowStock,
          value: '<= ${_lowUnits ?? ref.watch(prefsProvider).lowStock}',
          isOpen: _open == _Group.low,
          onTap: () => _toggle(_Group.low),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.lowStockHint,
                style: TextStyle(fontSize: 13, color: context.c.textMuted),
              ),
              const SizedBox(height: 12),
              Row(children: [_numberField(_low, l.transferQuantity)]),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _apply,
          child: Text(l.showResults),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
