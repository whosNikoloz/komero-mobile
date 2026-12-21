import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/sheet.dart';
import 'stats_range.dart';

/// Picking the analytics period, as a house sheet instead of Material's
/// full-screen range dialog.
///
/// The stock dialog took over the screen for a two-tap job, painted the
/// selection as a hard full-bleed block across six months of scroll, and said
/// nothing about how long the chosen period actually is. This shows one month
/// at a time (swipe or arrows), the two endpoints as a readable summary with
/// the next tap highlighted, and the length in days — which is the number an
/// operator is really choosing.
Future<StatsRange?> showStatsRangeSheet(
  BuildContext context,
  StatsRange current,
) async {
  final l = context.l;
  final draft = ValueNotifier<_Draft>(_Draft(current.from, current.to));

  try {
    final picked = await showKomeroSheet<StatsRange>(
      context,
      title: l.customRange,
      builder: (_) => _RangeCalendar(draft: draft),
      actions: [
        Builder(
          builder: (sheetContext) => ValueListenableBuilder<_Draft>(
            valueListenable: draft,
            builder: (_, value, _) => FilledButton(
              // Half a range cannot be applied, so the button goes quiet on
              // one endpoint rather than closing on a period nobody picked.
              onPressed: value.end == null
                  ? null
                  : () => Navigator.pop(
                      sheetContext,
                      StatsRange.custom(value.start, value.end!),
                    ),
              child: Text(l.apply),
            ),
          ),
        ),
        Builder(
          builder: (sheetContext) => OutlinedButton(
            onPressed: () => Navigator.pop(sheetContext),
            child: Text(l.cancel),
          ),
        ),
      ],
    );

    if (picked != null) HapticFeedback.selectionClick();

    return picked;
  } finally {
    draft.dispose();
  }
}

/// A named distance back from today, both ends counted: "1 day" is yesterday
/// and today, not today alone — one day on a calendar is two dates.
enum _Span { day, week, month, year }

/// Half-open while picking: [end] is null between the first tap and the
/// second, which is what lets the sheet show which end is waiting.
@immutable
class _Draft {
  const _Draft(this.start, this.end);

  final DateTime start;
  final DateTime? end;

  bool covers(DateTime day) {
    final last = end;
    if (last == null) return day == start;

    return !day.isBefore(start) && !day.isAfter(last);
  }

  /// Whole days, both ends included — the length the period really has.
  int get days => end == null ? 1 : end!.difference(start).inDays + 1;
}

class _RangeCalendar extends StatefulWidget {
  const _RangeCalendar({required this.draft});

  final ValueNotifier<_Draft> draft;

  @override
  State<_RangeCalendar> createState() => _RangeCalendarState();
}

class _RangeCalendarState extends State<_RangeCalendar> {
  static const _cell = 42.0;

  /// Six rows always, so the grid does not resize under the thumb when a
  /// month happens to need five.
  static const _rows = 6;

  late final DateTime _today;
  late final DateTime _firstMonth;
  late final DateTime _lastMonth;
  late final PageController _pages;
  late int _page;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    // Three years back covers anything the dashboard can read; the future has
    // no sales in it, so the calendar stops at this month.
    _firstMonth = DateTime(now.year - 3, now.month);
    _lastMonth = DateTime(now.year, now.month);
    _page = _monthsBetween(_firstMonth, widget.draft.value.end ?? _today);
    _pages = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  static int _monthsBetween(DateTime from, DateTime to) =>
      (to.year - from.year) * 12 + to.month - from.month;

  DateTime _monthAt(int page) =>
      DateTime(_firstMonth.year, _firstMonth.month + page);

  void _tap(DateTime day) {
    HapticFeedback.selectionClick();
    final draft = widget.draft.value;

    // A finished range starts over; an open one closes — and a tap before the
    // start reopens there rather than making a backwards range.
    widget.draft.value = draft.end != null || day.isBefore(draft.start)
        ? _Draft(day, null)
        : _Draft(draft.start, day);
  }

  /// The four spans an operator asks for by name, each read as the distance
  /// back from today: a day is yesterday and today, a month is this date last
  /// month through today — both ends of the span are in the range, which is
  /// what "from a day ago" means when you point at a calendar.
  static const _spans = [_Span.day, _Span.week, _Span.month, _Span.year];

  String _spanLabel(_Span span, L l) => switch (span) {
    _Span.day => l.rangeDay,
    _Span.week => l.rangeWeek,
    _Span.month => l.rangeMonth,
    _Span.year => l.rangeYear,
  };

  DateTime _startOf(_Span span) => switch (span) {
    _Span.day => _today.subtract(const Duration(days: 1)),
    _Span.week => _today.subtract(const Duration(days: 7)),
    _Span.month => DateTime(_today.year, _today.month - 1, _today.day),
    _Span.year => DateTime(_today.year - 1, _today.month, _today.day),
  };

  void _setSpan(_Span span) {
    HapticFeedback.selectionClick();
    widget.draft.value = _Draft(_startOf(span), _today);
    // The range now ends today, so the calendar has to be looking at today.
    final page = _monthsBetween(_firstMonth, _today);
    if (page != _page) {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _jump(int delta) {
    _pages.animateToPage(
      _page + delta,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  /// Narrow weekday names rotated into the locale's own week order.
  List<String> _weekdayNames(MaterialLocalizations material) => [
    for (var i = 0; i < 7; i++)
      material.narrowWeekdays[(material.firstDayOfWeekIndex + i) % 7],
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final material = MaterialLocalizations.of(context);
    final months = _monthsBetween(_firstMonth, _lastMonth) + 1;

    return ValueListenableBuilder<_Draft>(
      valueListenable: widget.draft,
      builder: (context, draft, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, span) in _spans.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _QuickChip(
                    label: _spanLabel(span, context.l),
                    selected:
                        draft.end == _today && draft.start == _startOf(span),
                    onTap: () => _setSpan(span),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _Summary(draft: draft),
          const SizedBox(height: 14),
          Row(
            children: [
              _Arrow(
                icon: Icons.chevron_left_rounded,
                onTap: _page > 0 ? () => _jump(-1) : null,
              ),
              Expanded(
                child: Text(
                  material.formatMonthYear(_monthAt(_page)),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
              ),
              _Arrow(
                icon: Icons.chevron_right_rounded,
                onTap: _page < months - 1 ? () => _jump(1) : null,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final name in _weekdayNames(material))
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: _cell * _rows,
            child: PageView.builder(
              controller: _pages,
              itemCount: months,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => _month(_monthAt(i), draft, material),
            ),
          ),
        ],
      ),
    );
  }

  Widget _month(DateTime month, _Draft draft, MaterialLocalizations material) {
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final offset = DateUtils.firstDayOffset(month.year, month.month, material);

    return Column(
      children: [
        for (var row = 0; row < _rows; row++)
          SizedBox(
            height: _cell,
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        final day = row * 7 + col - offset + 1;
                        if (day < 1 || day > days) {
                          return const SizedBox.shrink();
                        }

                        return _Day(
                          date: DateTime(month.year, month.month, day),
                          draft: draft,
                          today: _today,
                          lastAllowed: _today,
                          onTap: _tap,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The chosen period in words: both ends, the one waiting for a tap lit, and
/// how many days that comes to.
class _Summary extends StatelessWidget {
  const _Summary({required this.draft});

  final _Draft draft;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final open = draft.end == null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Flexible(
            child: _Endpoint(
              text: _dayLabel(draft.start, context),
              active: open,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 15,
              color: c.textMuted,
            ),
          ),
          Flexible(
            child: _Endpoint(
              text: draft.end == null ? '—' : _dayLabel(draft.end!, context),
              active: !open,
            ),
          ),
          const Spacer(),
          // The length is what is really being chosen, and the app already has
          // a short way to say a number of days — no second phrasing invented.
          Text(
            l.rangeDaysShort(draft.days),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: open ? c.textMuted : c.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One named span. Lit while the draft happens to be exactly that span
/// ending today, so picking days by hand quietly un-lights it.
class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 34,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? c.primary.withValues(alpha: 0.12)
                : c.surfaceHover,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? c.primary : c.border),
          ),
          child: FittedBox(
            // "1 неделя" is twice the width of "1 day"; four of them share a
            // phone row, so the longest shrinks instead of wrapping.
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? c.primary : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "2 Dec", not "2 Dec 2026": the year is noise inside a sheet that cannot
/// leave this year without saying so, and it was what truncated the endpoint.
String _dayLabel(DateTime d, BuildContext context) {
  final tag = context.localeTag;

  return d.year == DateTime.now().year
      ? DateFormat.MMMd(tag).format(d)
      : DateFormat.yMMMd(tag).format(d);
}

class _Endpoint extends StatelessWidget {
  const _Endpoint({required this.text, required this.active});

  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: active ? c.card : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: active ? c.primary : Colors.transparent),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: active ? c.primary : c.text,
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return IconButton(
      onPressed: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 22),
      color: c.text,
      disabledColor: c.textDisabled,
    );
  }
}

/// One day. The stretch between the ends is a soft tint running edge to edge
/// through each cell, so a week reads as one continuous band; the two ends sit
/// on it as filled circles, and today keeps a ring when it is neither.
class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.draft,
    required this.today,
    required this.lastAllowed,
    required this.onTap,
  });

  final DateTime date;
  final _Draft draft;
  final DateTime today;
  final DateTime lastAllowed;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final disabled = date.isAfter(lastAllowed);
    final isStart = date == draft.start;
    final isEnd = date == draft.end;
    final isEdge = isStart || isEnd;
    final inRange = draft.covers(date);
    final band = c.primary.withValues(alpha: 0.12);
    final single = draft.end == null || draft.start == draft.end;

    return Semantics(
      selected: inRange,
      button: !disabled,
      child: InkResponse(
        onTap: disabled ? null : () => onTap(date),
        radius: 22,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (inRange && !single)
              Positioned.fill(
                child: Row(
                  children: [
                    // The half behind an endpoint stays clear, so the band
                    // runs into the circle instead of past it.
                    Expanded(
                      child: ColoredBox(
                        color: isStart ? Colors.transparent : band,
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: isEnd ? Colors.transparent : band,
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isEdge
                    ? c.primary
                    : (inRange ? band : Colors.transparent),
                border: date == today && !isEdge
                    ? Border.all(color: c.primary, width: 1.4)
                    : null,
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isEdge || date == today
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: disabled
                      ? c.textDisabled
                      : isEdge
                      ? c.primaryForeground
                      : inRange
                      ? c.primary
                      : c.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
