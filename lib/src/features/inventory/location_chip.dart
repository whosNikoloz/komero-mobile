import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/select.dart';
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
class LocationChip extends ConsumerWidget {
  const LocationChip({super.key, this.includeAll = true});

  /// false: the screen needs an actual branch (a count sheet belongs to one),
  /// so "every branch" is not on the list.
  final bool includeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final locations = ref.watch(locationsProvider).value;
    final selected = ref.watch(selectedLocationProvider);

    if (locations == null || locations.length < 2) {
      return const SizedBox.shrink();
    }

    final current = locations.where((loc) => loc.id == selected).firstOrNull;

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: SelectPill<String?>(
        title: l.location,
        icon: LucideIcons.warehouse,
        // The name only when one is picked: "every branch" is the resting
        // state and says nothing worth the width.
        showLabel: false,
        active: current != null,
        maxLabelWidth: 92,
        value: current?.id,
        options: [
          if (includeAll)
            SelectOption(
              value: null,
              label: l.allLocations,
              icon: LucideIcons.boxes,
            ),
          for (final loc in locations)
            SelectOption(
              value: loc.id,
              label: loc.name,
              icon: loc.kind == StockLocationKind.store
                  ? LucideIcons.store
                  : LucideIcons.warehouse,
              trailing: loc.isWebSource
                  ? Icon(LucideIcons.globe, size: 14, color: c.textMuted)
                  : null,
            ),
        ],
        onChanged: (id) =>
            ref.read(selectedLocationProvider.notifier).state = id,
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
