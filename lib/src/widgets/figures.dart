import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../core/theme/tokens.dart';
import 'common.dart';

/// The pieces an analytics page is set from: type and space on the page's own
/// background instead of a stack of bordered cards.

/// Digits of one width, so a number that is counting does not shiver.
const kTabular = [FontFeature.tabularFigures()];

/// A value that grows from nothing the first time it is seen, and from where it
/// stands whenever it changes. Everything that moves on these pages (numbers,
/// bars, the chart's line) moves through this, so it all moves alike.
///
/// "Seen" is on screen, not built: a number below the fold would otherwise have
/// finished counting before anybody scrolled to it. Until then it is drawn at
/// its real value, so a missed sighting shows a still number, never a wrong one.
class Grow extends StatefulWidget {
  const Grow({super.key, required this.value, required this.builder});

  final num value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> with SingleTickerProviderStateMixin {
  /// Fast away, long settle, no overshoot: a total must not pass itself.
  static const _curve = Cubic(0.16, 1, 0.3, 1);

  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late double _to = widget.value.toDouble();
  double _from = 0;
  bool _seen = false;
  bool _below = false;
  ScrollPosition? _scroll;

  double get _now =>
      _below ? _to : lerpDouble(_from, _to, _curve.transform(_time.value))!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_seen) return;

    _scroll?.removeListener(_look);
    _scroll = Scrollable.maybeOf(context)?.position?..addListener(_look);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void didUpdateWidget(Grow old) {
    super.didUpdateWidget(old);

    final next = widget.value.toDouble();

    if (next == _to) return;

    _from = _now;
    _to = next;

    if (_seen) _run();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    _time.dispose();
    super.dispose();
  }

  void _look() {
    if (!mounted || _seen) return;

    final box = context.findRenderObject();

    if (box is! RenderBox || !box.hasSize) return;

    if (box.localToGlobal(Offset.zero).dy >=
        MediaQuery.sizeOf(context).height) {
      if (!_below) setState(() => _below = true);

      return;
    }

    _scroll?.removeListener(_look);
    setState(() {
      _seen = true;
      _below = false;
      _from = 0;
    });
    _run();
  }

  void _run() {
    // Asked for less motion: the number is simply there.
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.value = 1;
    } else {
      _time.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _time,
    builder: (context, _) => widget.builder(context, _now),
  );
}

/// A number that counts up to itself. Read out once, as what it ends on.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.format, this.style});

  final num value;
  final String Function(num value) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    label: format(value),
    excludeSemantics: true,
    child: Grow(
      value: value,
      builder: (_, now) => Text(
        // A whole number counts in whole numbers.
        format(
          now == value
              ? value
              : value is int || value % 1 == 0
              ? now.round()
              : now,
        ),
        maxLines: 1,
        style: (style ?? const TextStyle()).copyWith(fontFeatures: kTabular),
      ),
    ),
  );
}

/// The page's one big number. Shrinks rather than ending in dots.
class Headline extends StatelessWidget {
  const Headline(this.value, {super.key, required this.format, this.size = 44});

  final num value;
  final String Function(num value) format;
  final double size;

  static TextStyle style(BuildContext context, double size) => TextStyle(
    fontSize: size,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: size * -0.03,
    fontFeatures: kTabular,
    color: context.c.text,
  );

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: CountUp(value, format: format, style: style(context, size)),
  );
}

/// A part of the page. A band across the whole screen ends the part before it:
/// title and space alone left the parts running into one another.
class PageSection extends StatelessWidget {
  const PageSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.onOpen,
    this.isFirst = false,
  });

  final String title;
  final Widget child;

  /// Opens the page, so there is nothing above to be told apart from.
  final bool isFirst;
  final Widget? trailing;

  /// Where the title leads, when there is more to see.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    final heading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: c.text,
            ),
          ),
        ),
        if (onOpen != null)
          Icon(LucideIcons.chevron_right, size: 24, color: c.textMuted),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isFirst) ...[
            const PartBand(),
            const SizedBox(height: 24),
          ],
          // A control that does not fit beside the title drops under it, rather
          // than breaking a long Georgian word in two.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (onOpen == null)
                Semantics(header: true, child: heading)
              else
                Semantics(
                  button: true,
                  child: InkWell(
                    onTap: onOpen,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: heading,
                    ),
                  ),
                ),
              ?trailing,
            ],
          ),
          SizedBox(height: onOpen == null ? 10 : 4),
          child,
        ],
      ),
    );
  }
}

/// A number over its name. A null [value] has not arrived, which is not 0.
class Figure extends StatelessWidget {
  const Figure({
    super.key,
    required this.label,
    required this.value,
    required this.format,
    this.color,
  });

  final String label;
  final num? value;
  final String Function(num value) format;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final style = TextStyle(
      fontSize: 22,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      color: color ?? c.text,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: value == null
              ? Text('—', style: style.copyWith(color: c.textDisabled))
              : CountUp(value!, format: format, style: style),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, height: 1.3, color: c.textMuted),
        ),
      ],
    );
  }
}

/// [figures] in even columns, [perRow] to a line.
class FigureGrid extends StatelessWidget {
  const FigureGrid(this.figures, {super.key, this.perRow = 3});

  final List<Figure> figures;
  final int perRow;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < figures.length; i += perRow) ...[
        if (i > 0) const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var n = i; n < i + perRow; n++) ...[
              if (n > i) const SizedBox(width: 14),
              Expanded(
                child: n < figures.length ? figures[n] : const SizedBox(),
              ),
            ],
          ],
        ),
      ],
    ],
  );
}

/// A bar that fills to [share] of its width.
class ShareBar extends StatelessWidget {
  const ShareBar(this.share, {super.key, this.color, this.height = 8});

  final double share;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final full = share.clamp(0.0, 1.0);

    return Container(
      height: height,
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(height),
      ),
      child: Grow(
        value: full,
        builder: (_, now) => FractionallySizedBox(
          widthFactor: now,
          child: Container(
            decoration: BoxDecoration(
              color: color ?? c.primary,
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        ),
      ),
    );
  }
}

/// Days as one line with nothing around it: no grid and no scale. A finger on
/// it picks a day, [onPick] says which, and the page prints that day's number
/// where its total was, so the exact value is read big rather than in a bubble.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.days,
    required this.values,
    required this.onPick,
    this.second,
    this.height = 170,
  });

  final List<DateTime> days;
  final List<num> values;

  /// Drawn thinner under the first, on the same scale.
  final List<num>? second;

  /// The day under the finger, null once it is lifted.
  final ValueChanged<int?> onPick;
  final double height;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _picked;

  void _pick(int? day) {
    if (day == _picked) return;

    setState(() => _picked = day);

    if (day != null) HapticFeedback.selectionClick();

    widget.onPick(day);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final days = widget.days;
    final top = widget.values.fold<num>(0, math.max).toDouble();
    final dates = MaterialLocalizations.of(context);

    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: Grow(
            value: 1,
            builder: (_, shown) => ClipRect(
              clipper: _Reveal(shown),
              child: LayoutBuilder(
                builder: (_, box) {
                  void at(Offset finger) => _pick(
                    (finger.dx / box.maxWidth * (days.length - 1)).round().clamp(
                      0,
                      days.length - 1,
                    ),
                  );

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => at(d.localPosition),
                    onTapUp: (_) => _pick(null),
                    onTapCancel: () => _pick(null),
                    // Sideways only: up and down is the page scrolling.
                    onHorizontalDragStart: (d) => at(d.localPosition),
                    onHorizontalDragUpdate: (d) => at(d.localPosition),
                    onHorizontalDragEnd: (_) => _pick(null),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _TrendPainter(
                          values: widget.values,
                          second: widget.second,
                          picked: _picked,
                          top: top == 0 ? 1 : top * 1.08,
                          colors: c,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Where it starts and ends; the days between are under the finger.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final day in {days.first, days.last})
              Text(
                dates.formatShortMonthDay(day),
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
          ],
        ),
      ],
    );
  }
}

/// The lines of [TrendChart], the floor under them and the mark on [picked].
class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.second,
    required this.picked,
    required this.top,
    required this.colors,
  });

  final List<num> values;
  final List<num>? second;
  final int? picked;
  final double top;
  final KomeroColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;

    Offset at(List<num> line, int i) => Offset(
      line.length == 1 ? size.width / 2 : size.width * i / (line.length - 1),
      size.height * (1 - line[i] / top),
    );

    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()..color = c.border,
    );

    final lines = [
      (values, c.primary, 2.5),
      if (second case final second?) (second, c.success, 2.0),
    ];

    for (final (line, color, width) in lines) {
      if (line.isEmpty) continue;

      final points = [for (var i = 0; i < line.length; i++) at(line, i)];

      // One day is a point, not a line.
      if (points.length == 1) {
        canvas.drawCircle(points.single, 4, Paint()..color = color);
        continue;
      }

      final path = trendPath(points);

      if (line == values) {
        canvas.drawPath(
          Path.from(path)
            ..lineTo(size.width, size.height)
            ..lineTo(0, size.height)
            ..close(),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.16),
                color.withValues(alpha: 0),
              ],
            ).createShader(Offset.zero & size),
        );
      }

      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final day = picked;

    if (day == null || day >= values.length) return;

    final x = at(values, day).dx;

    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()..color = c.borderStrong,
    );

    for (final (line, color, _) in lines) {
      if (day >= line.length) continue;

      canvas
        ..drawCircle(at(line, day), 6.25, Paint()..color = c.card)
        ..drawCircle(at(line, day), 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.picked != picked ||
      old.top != top ||
      old.colors != colors ||
      !listEquals(old.values, values) ||
      !listEquals(old.second, second);
}

/// A smooth line through evenly spaced [points] that never leaves the range of
/// the two it is between: takings do not dip below nothing between two quiet
/// days. (Monotone cubic: flat at every peak and valley, else the harmonic mean
/// of the slopes on either side.)
@visibleForTesting
Path trendPath(List<Offset> points) {
  final step = points[1].dx - points[0].dx;
  final rise = [
    for (var i = 1; i < points.length; i++) points[i].dy - points[i - 1].dy,
  ];

  double slope(int i) {
    if (i == 0) return rise.first;
    if (i == rise.length) return rise.last;

    final (a, b) = (rise[i - 1], rise[i]);

    return a * b <= 0 ? 0 : 2 * a * b / (a + b);
  }

  final path = Path()..moveTo(points[0].dx, points[0].dy);

  for (var i = 1; i < points.length; i++) {
    final (from, to) = (points[i - 1], points[i]);

    path.cubicTo(
      from.dx + step / 3,
      from.dy + slope(i - 1) / 3,
      to.dx - step / 3,
      to.dy - slope(i) / 3,
      to.dx,
      to.dy,
    );
  }

  return path;
}

/// Uncovers the chart from its first day to its last. The room around it is for
/// the dot of a day at the edge.
class _Reveal extends CustomClipper<Rect> {
  const _Reveal(this.shown);

  final double shown;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-8, -8, (size.width + 16) * shown - 8, size.height + 8);

  @override
  bool shouldReclip(_Reveal old) => old.shown != shown;
}
