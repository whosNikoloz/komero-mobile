import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/order.dart';
import '../../widgets/filter_sheet.dart';
import '../../widgets/sheet.dart';
import 'order_filter.dart';

Future<OrderFilter?> showOrderFilterSheet(
  BuildContext context, {
  required OrderFilter current,
}) {
  return showKomeroSheet<OrderFilter>(
    context,
    title: context.l.orderFilters,
    builder: (_) => _OrderFilterBody(initial: current),
  );
}

class _OrderFilterBody extends StatefulWidget {
  const _OrderFilterBody({required this.initial});

  final OrderFilter initial;

  @override
  State<_OrderFilterBody> createState() => _OrderFilterBodyState();
}

enum _Group { status, channel, date, amount, flags }

class _OrderFilterBodyState extends State<_OrderFilterBody> {
  late OrderFilter _draft = widget.initial;

  /// One group open at a time, so the sheet stays a handful of readable
  /// lines however many statuses a store uses.
  _Group? _open;

  late final _min = TextEditingController(
    text: widget.initial.minTotal?.toString() ?? '',
  );
  late final _max = TextEditingController(
    text: widget.initial.maxTotal?.toString() ?? '',
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _set(OrderFilter next) => setState(() => _draft = next);

  void _toggle(_Group group) =>
      setState(() => _open = _open == group ? null : group);

  void _toggleStatus(OrderStatus status) {
    final next = {..._draft.statuses};

    if (!next.remove(status)) next.add(status);

    _set(_draft.copyWith(statuses: next));
  }

  String _rangeLabel(L l, OrderDateRange range) => switch (range) {
    OrderDateRange.any => l.anyDate,
    OrderDateRange.today => l.today,
    OrderDateRange.last7Days => l.last7Days,
    OrderDateRange.last30Days => l.last30Days,
    OrderDateRange.custom => l.customRange,
  };

  static String _day(DateTime d) {
    final month = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');

    return '${d.year}-$month-$day';
  }

  Future<void> _pickDay({required bool isFrom}) async {
    final now = DateTime.now();
    final current = (isFrom ? _draft.from : _draft.to) ?? now;

    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
    );

    if (picked == null) return;

    _set(
      _draft.copyWith(
        dateRange: OrderDateRange.custom,
        from: isFrom ? picked : null,
        to: isFrom ? null : picked,
      ),
    );
  }

  String? get _dateSummary {
    if (_draft.dateRange == OrderDateRange.any) return null;

    if (_draft.dateRange != OrderDateRange.custom) {
      return _rangeLabel(context.l, _draft.dateRange);
    }

    final from = _draft.from;
    final to = _draft.to;

    if (from == null && to == null) return context.l.customRange;
    if (to == null) return '${_day(from!)} ...';
    if (from == null) return '... ${_day(to)}';

    return '${_day(from)} - ${_day(to)}';
  }

  String? get _amountSummary {
    final min = _draft.minTotal;
    final max = _draft.maxTotal;

    if (min == null && max == null) return null;
    if (max == null) return '>= $min';
    if (min == null) return '<= $max';

    return '$min - $max';
  }

  String? get _statusSummary {
    if (_draft.statuses.isEmpty) return null;

    final l = context.l;

    return _draft.statuses.length <= 2
        ? [for (final s in _draft.statuses) l.orderStatusLabel(s)].join(', ')
        : l.bulkSelected(_draft.statuses.length);
  }

  String? get _flagSummary {
    final l = context.l;
    final on = [
      if (_draft.onlyGuest) l.guestOrder,
      if (_draft.onlyPreOrder) l.preOrder,
      if (_draft.onlyCompany) l.legalEntity,
    ];

    return on.isEmpty ? null : on.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final active = _draft.activeCount;
    final isCustom = _draft.dateRange == OrderDateRange.custom;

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
                  _set(const OrderFilter());
                },
                child: Text(l.clearAll),
              ),
            ],
          ),

        FilterRow(
          icon: LucideIcons.flag,
          label: l.status,
          value: _statusSummary,
          isOpen: _open == _Group.status,
          onTap: () => _toggle(_Group.status),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in OrderStatus.values)
                FilterChip(
                  label: Text(l.orderStatusLabel(status)),
                  selected: _draft.statuses.contains(status),
                  showCheckmark: false,
                  onSelected: (_) => _toggleStatus(status),
                ),
            ],
          ),
        ),

        FilterRow(
          icon: LucideIcons.store,
          label: l.channel,
          value: _draft.channel == null
              ? null
              : l.orderChannelLabel(_draft.channel!),
          isOpen: _open == _Group.channel,
          onTap: () => _toggle(_Group.channel),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(l.all),
                selected: _draft.channel == null,
                showCheckmark: false,
                onSelected: (_) => _set(_draft.copyWith(clearChannel: true)),
              ),
              for (final channel in OrderChannel.values)
                ChoiceChip(
                  label: Text(l.orderChannelLabel(channel)),
                  selected: _draft.channel == channel,
                  showCheckmark: false,
                  onSelected: (_) => _set(_draft.copyWith(channel: channel)),
                ),
            ],
          ),
        ),

        FilterRow(
          icon: LucideIcons.calendar,
          label: l.dateRange,
          value: _dateSummary,
          isOpen: _open == _Group.date,
          onTap: () => _toggle(_Group.date),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final range in OrderDateRange.values)
                    if (range != OrderDateRange.custom)
                      ChoiceChip(
                        label: Text(_rangeLabel(l, range)),
                        selected: _draft.dateRange == range,
                        showCheckmark: false,
                        onSelected: (_) =>
                            _set(_draft.copyWith(dateRange: range)),
                      ),
                ],
              ),
              const SizedBox(height: 10),
              // Two dates, for the question the presets cannot answer:
              // last month's orders, or the week a campaign ran.
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDay(isFrom: true),
                      icon: const Icon(LucideIcons.calendar_check, size: 17),
                      label: Text(
                        isCustom && _draft.from != null
                            ? _day(_draft.from!)
                            : l.priceMin,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDay(isFrom: false),
                      icon: const Icon(LucideIcons.calendar, size: 17),
                      label: Text(
                        isCustom && _draft.to != null
                            ? _day(_draft.to!)
                            : l.priceMax,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        FilterRow(
          icon: LucideIcons.banknote,
          label: l.total,
          value: _amountSummary,
          isOpen: _open == _Group.amount,
          onTap: () => _toggle(_Group.amount),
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
                          ? _draft.copyWith(clearMinTotal: true)
                          : _draft.copyWith(minTotal: value),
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
                          ? _draft.copyWith(clearMaxTotal: true)
                          : _draft.copyWith(maxTotal: value),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        FilterRow(
          icon: LucideIcons.tag,
          label: l.filters,
          value: _flagSummary,
          isOpen: _open == _Group.flags,
          onTap: () => _toggle(_Group.flags),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: Text(l.guestOrder),
                selected: _draft.onlyGuest,
                showCheckmark: false,
                onSelected: (on) => _set(_draft.copyWith(onlyGuest: on)),
              ),
              FilterChip(
                label: Text(l.preOrder),
                selected: _draft.onlyPreOrder,
                showCheckmark: false,
                onSelected: (on) => _set(_draft.copyWith(onlyPreOrder: on)),
              ),
              FilterChip(
                label: Text(l.legalEntity),
                selected: _draft.onlyCompany,
                showCheckmark: false,
                onSelected: (on) => _set(_draft.copyWith(onlyCompany: on)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        Text(
          l.orderFilterNote,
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
