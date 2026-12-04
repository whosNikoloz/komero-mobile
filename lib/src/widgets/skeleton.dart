import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';

/// The app's loading state: the shape of the content, lit by a slow sweep,
/// instead of a spinner.
///
/// A spinner says "wait" and nothing else. A skeleton says what is coming and
/// how much of it, so the screen does not jump when the data lands — the rows
/// are already in their final places.
///
/// One shader for the whole group rather than one per row: [Shimmer] wraps a
/// skeleton tree and masks all of it in a single pass, so a sheet of twelve
/// bones is lit by one light travelling across the page rather than by twelve
/// little ones each starting over at its own left edge.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  // Unhurried. A fast sweep reads as a progress bar — something being used up
  // — where a slow one reads as a surface catching the light, which is the
  // difference between a screen that feels late and one that feels composed.
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    // Reduced motion gets the bones without the sweep — and it keeps the
    // repeat out of widget tests, where an endless animation means
    // pumpAndSettle never returns.
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.stop();

      return widget.child;
    }

    if (!_sweep.isAnimating) _sweep.repeat();

    return AnimatedBuilder(
      animation: _sweep,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          // Off the horizontal: a band raked across the page catches the
          // corners at different moments, which is what stops a column of
          // bars from flashing in unison like a status light.
          begin: const Alignment(-1, -0.6),
          end: const Alignment(1, 0.6),
          colors: [
            Colors.transparent,
            c.skeletonSheen.withValues(alpha: 0.45),
            c.skeletonSheen.withValues(alpha: 0.9),
            c.skeletonSheen.withValues(alpha: 0.45),
            Colors.transparent,
          ],
          // A narrow band with soft shoulders, so the light has an edge
          // without having a seam.
          stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
          transform: _SweepTransform(_sweep.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

/// Slides the gradient across the box and then holds it off-screen for a beat
/// before the next pass.
///
/// Travelling 1.6 box-widths in each direction rather than exactly 1 is what
/// buys the pause: the light leaves, the bones rest, the light comes back.
/// A sweep with no gap is a loop you notice.
class _SweepTransform extends GradientTransform {
  const _SweepTransform(this.progress);

  final double progress;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    // Ease the travel so the band accelerates in and decelerates out instead
    // of crossing at a constant machine pace.
    final eased = Curves.easeInOutSine.transform(progress);

    return Matrix4.translationValues(bounds.width * (eased * 3.2 - 1.6), 0, 0);
  }
}

/// One block standing in for a line of text or a thumbnail.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({super.key, this.width, this.height = 12, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        // A flat fill reads as a grey rectangle; a shallow vertical fade reads
        // as a surface with a light above it, which is the whole difference
        // between a wireframe and a skeleton.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.skeletonBase,
            Color.lerp(c.skeletonBase, c.skeletonSheen, 0.35)!,
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// A round bone, for anything drawn in a circle.
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      SkeletonBar(width: size, height: size, radius: size / 2);
}

/// The bones of a list: the row geometry the real list will have, repeated.
/// Rows are deliberately uneven in width — a column of identical bars reads as
/// a loading graphic, uneven ones read as text that has not arrived.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.rows = 8,
    this.hasThumb = false,
    this.padding = const EdgeInsets.only(top: 4),
  });

  /// The minimum. Given a bounded box, the list draws enough rows to reach
  /// the bottom of it — a page of bones that stops two thirds of the way down
  /// says the content ends there, and then the real list does not.
  final int rows;
  final bool hasThumb;
  final EdgeInsetsGeometry padding;

  /// Row content plus its 13pt of padding each side, plus the hairline.
  double get _rowHeight => hasThumb ? 69 : 57;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Unbounded means this is inside a scroll view, where "fill the box"
        // has no meaning — and where an OverflowBox would have no size to
        // take. The caller's count is the answer there.
        if (!box.maxHeight.isFinite) return _rows(context, rows);

        final count = math.max(rows, (box.maxHeight / _rowHeight).ceil());

        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: double.infinity,
            child: _rows(context, count),
          ),
        );
      },
    );
  }

  Widget _rows(BuildContext context, int rows) {
    final c = context.c;

    return Shimmer(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows; i++) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, indent: 16, color: c.border),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
                child: Row(
                  children: [
                    if (hasThumb) ...[
                      const SkeletonBar(width: 42, height: 42, radius: 10),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBar(
                            width: [140.0, 190.0, 165.0][i % 3],
                            height: 13,
                          ),
                          const SizedBox(height: 8),
                          SkeletonBar(
                            width: [90.0, 70.0, 110.0][i % 3],
                            height: 9,
                            radius: 4.5,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const SkeletonBar(width: 48, height: 13),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The bones of a panel of labelled rows — the shape Home's metric blocks
/// take, so the card does not resize when the figures arrive.
class SkeletonPanel extends StatelessWidget {
  const SkeletonPanel({super.key, this.rows = 3});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Shimmer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            for (var i = 0; i < rows; i++)
              Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: i == rows - 1
                      ? null
                      : Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    SkeletonBar(
                      width: [84.0, 64.0, 104.0][i % 3],
                      height: 10,
                      radius: 5,
                    ),
                    const Spacer(),
                    const SkeletonBar(width: 56, height: 13),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The bones of a detail or edit page: a media strip, then labelled fields.
/// Opening a product used to park a spinner in the middle of an empty page;
/// this shows the page that is coming.
class SkeletonForm extends StatelessWidget {
  const SkeletonForm({super.key, this.fields = 5, this.hasMedia = true});

  final int fields;
  final bool hasMedia;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasMedia) ...[
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    const SkeletonBar(width: 76, height: 76, radius: 12),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
              const SizedBox(height: 24),
            ],
            for (var i = 0; i < fields; i++) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SkeletonBar(
                  width: [72.0, 96.0, 58.0][i % 3],
                  height: 9,
                  radius: 4.5,
                ),
              ),
              const SizedBox(height: 9),
              const SkeletonBar(height: 48, radius: 12),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }
}

/// A block of the same bones, for a chart or any other panel that is taller
/// than it is detailed.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, required this.height, this.radius = 12});

  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SkeletonBar(height: height, radius: radius),
    );
  }
}

/// The bones of a grouped card of rows — what the settings-style lists and the
/// action cards load into. Icon tile, label, and nothing on the right, so it
/// does not promise a value column the real rows will not have.
class SkeletonGroup extends StatelessWidget {
  const SkeletonGroup({super.key, this.rows = 4});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Shimmer(
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < rows; i++) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, color: c.border, indent: 54),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    const SkeletonBar(width: 28, height: 28, radius: 8),
                    const SizedBox(width: 12),
                    SkeletonBar(width: [120.0, 86.0, 148.0][i % 3], height: 12),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
