import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import 'inventory_screen.dart' show locationsProvider, selectedLocationProvider;

/// The branch filter, shared by every inventory screen.
///
/// One control, one provider: balances, the ledger, the transfer history and
/// the count sheets all read [selectedLocationProvider], so picking a branch
/// once narrows every one of them and the operator never has to say which
/// shop they are standing in twice.
///
/// Drawn as a compact pill rather than a Material [Chip]: it sits beside the
/// status control, and a full-size chip there left the row crowded and the
/// branch name cut in half. Hidden outright for a single-location tenant —
/// there is nothing to pick, and an empty control is worse than no control.
/// Stands for "every branch" in the menu below.
///
/// Not `null`: [PopupMenuButton] cannot tell a null result from a dismissed
/// menu — it reports both as a cancel — so the one row an operator most often
/// wants, all branches, was the one row that did nothing when tapped.
const _kAllLocations = '__all__';

class LocationChip extends ConsumerWidget {
  const LocationChip({super.key, this.includeAll = true});

  /// false: the screen needs an actual branch (a count sheet belongs to one),
  /// so "every branch" is not on the menu.
  final bool includeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final locations = ref.watch(locationsProvider).value;
    final selected = ref.watch(selectedLocationProvider);

    if (locations == null || locations.length < 2) return const SizedBox.shrink();

    final current = locations.where((loc) => loc.id == selected).firstOrNull;
    final active = current != null;

    final pill = PopupMenuButton<String>(
      tooltip: l.location,
      color: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.border),
      ),
      position: PopupMenuPosition.under,
      onSelected: (value) {
        HapticFeedback.selectionClick();
        ref.read(selectedLocationProvider.notifier).state =
            value == _kAllLocations ? null : value;
      },
      itemBuilder: (_) => [
        if (includeAll)
          PopupMenuItem(
            value: _kAllLocations,
            height: 44,
            child: _MenuRow(
              icon: Icons.all_inbox_outlined,
              label: l.allLocations,
              selected: selected == null,
            ),
          ),
        for (final loc in locations)
          PopupMenuItem(
            value: loc.id,
            height: 44,
            child: _MenuRow(
              icon: loc.kind == StockLocationKind.store
                  ? Icons.storefront_outlined
                  : Icons.warehouse_outlined,
              label: loc.name,
              trailing: loc.isWebSource
                  ? Icon(Icons.language, size: 14, color: c.textMuted)
                  : null,
              selected: loc.id == selected,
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warehouse_outlined,
              size: 15,
              color: active ? c.primary : c.textSecondary,
            ),
            // The name only when one is picked: "every branch" is the resting
            // state and says nothing worth the width.
            if (active) ...[
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 92),
                child: Text(
                  current.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.primary,
                  ),
                ),
              ),
            ],
            Icon(
              Icons.expand_more,
              size: 15,
              color: active ? c.primary : c.textMuted,
            ),
          ],
        ),
      ),
    );

    return Padding(padding: const EdgeInsets.only(left: 8), child: pill);
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.selected,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tint = selected ? c.primary : c.textSecondary;

    return Row(
      children: [
        Icon(icon, size: 17, color: tint),
        const SizedBox(width: 10),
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
        if (trailing case final widget?) ...[const SizedBox(width: 6), widget],
        if (selected) ...[
          const SizedBox(width: 6),
          Icon(Icons.check, size: 15, color: c.primary),
        ],
      ],
    );
  }
}

/// The status filter every inventory list wears: one segmented control, full
/// width, with the branch pill beside it when the store has more than one
/// branch.
///
/// Three chips in a scrolling row was the wrong control for a choice of three
/// — it read as a list of tags, wrapped badly in Georgian, and left the branch
/// picker hanging half off the right edge.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.trailing,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  /// Defaults to the shared branch picker; pass something else, or a
  /// [SizedBox.shrink], where that is not wanted.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: SegmentedSwitch(
              labels: labels,
              selected: selected,
              onSelect: onSelect,
            ),
          ),
          // The pill carries its own leading gap, so a single-branch store —
          // where it draws nothing — leaves no hole beside the control.
          trailing ?? const LocationChip(),
        ],
      ),
    );
  }
}
