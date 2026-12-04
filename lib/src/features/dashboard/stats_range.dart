import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/common.dart';

/// The period every analytics number on Home and in Behaviour is read over.
///
/// One range object rather than a `days` int, because a custom range has no
/// day count that round-trips: the API wants two dates and the control wants
/// to know which preset is lit.
@immutable
class StatsRange {
  const StatsRange._(this.preset, this.from, this.to);

  /// A preset counted back from today, today included — 7 days means today
  /// and the six before it, which is what an operator means by "this week".
  factory StatsRange.preset(RangePreset preset) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);

    return StatsRange._(
      preset,
      end.subtract(Duration(days: preset.days - 1)),
      end,
    );
  }

  factory StatsRange.custom(DateTime from, DateTime to) =>
      StatsRange._(RangePreset.custom, from, to);

  final RangePreset preset;
  final DateTime from;
  final DateTime to;

  /// Whole days covered, today included. Used to size the previous period.
  int get days => to.difference(from).inDays + 1;

  String label(BuildContext context) {
    final l = context.l;

    return switch (preset) {
      RangePreset.today => l.today,
      RangePreset.days7 => l.rangeDays(7),
      RangePreset.days30 => l.rangeDays(30),
      RangePreset.days90 => l.rangeDays(90),
      RangePreset.custom =>
        '${shortDay(from, context)} – ${shortDay(to, context)}',
    };
  }

  static String shortDay(DateTime d, BuildContext context) =>
      MaterialLocalizations.of(context).formatShortDate(d);

  @override
  bool operator ==(Object other) =>
      other is StatsRange &&
      other.preset == preset &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(preset, from, to);
}

enum RangePreset {
  today(1),
  days7(7),
  days30(30),
  days90(90),
  custom(0);

  const RangePreset(this.days);

  final int days;
}

/// Shared by Home and the Behaviour screen, so moving the period in one place
/// moves it in both and the two can never show different weeks.
final statsRangeProvider = StateProvider(
  (_) => StatsRange.preset(RangePreset.days30),
);

/// The period control: one segmented switch, not a scrolling row of chips.
///
/// Five chips at a tappable size never fitted a phone, so the row scrolled —
/// which hid options past the right edge, let the whole thing drift sideways
/// under a thumb, and read as five separate buttons instead of as one setting
/// with four values. A segmented control states the choice once and fits
/// without scrolling; the custom range — the only option that opens something
/// rather than setting something — sits beside it as its own button.
class RangeChips extends ConsumerWidget {
  const RangeChips({super.key});

  /// The four counted-back presets. `custom` is the trailing button.
  static const _presets = [
    RangePreset.today,
    RangePreset.days7,
    RangePreset.days30,
    RangePreset.days90,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final range = ref.watch(statsRangeProvider);
    final isCustom = range.preset == RangePreset.custom;

    Future<void> pickCustom() async {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        initialDateRange: DateTimeRange(start: range.from, end: range.to),
      );

      if (picked == null) return;

      ref.read(statsRangeProvider.notifier).state = StatsRange.custom(
        picked.start,
        picked.end,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedSwitch(
                labels: [for (final p in _presets) _shortLabel(p, l)],
                // Nothing in the switch is lit while a custom range is on, so
                // the two controls never both claim to be the current period.
                selected: isCustom ? -1 : _presets.indexOf(range.preset),
                onSelect: (i) => ref.read(statsRangeProvider.notifier).state =
                    StatsRange.preset(_presets[i]),
              ),
            ),
            const SizedBox(width: 8),
            _CalendarButton(
              selected: isCustom,
              tooltip: l.customRange,
              onTap: pickCustom,
            ),
          ],
        ),
        // The dates only need saying when the switch is not saying them.
        if (isCustom)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 2),
            child: Text(
              range.label(context),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.primary,
              ),
            ),
          ),
      ],
    );
  }

  /// "Last 30 days" is the right words for a menu and the wrong ones for a
  /// segment — four of those do not fit a phone in any of the three languages.
  static String _shortLabel(RangePreset p, L l) =>
      p == RangePreset.today ? l.today : l.rangeDaysShort(p.days);
}

/// The custom range, as a square button beside the switch: it opens a picker
/// rather than setting a value, so it does not belong among the segments.
class _CalendarButton extends StatelessWidget {
  const _CalendarButton({
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final bool selected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: SegmentedSwitch.height,
            height: SegmentedSwitch.height,
            decoration: BoxDecoration(
              color: selected
                  ? c.primary.withValues(alpha: 0.12)
                  : c.surfaceHover,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: selected ? c.primary : c.border),
            ),
            child: Icon(
              Icons.date_range_rounded,
              size: 17,
              color: selected ? c.primary : c.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
