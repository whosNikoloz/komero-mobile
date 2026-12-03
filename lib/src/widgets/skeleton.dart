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
/// skeleton tree and masks all of it in a single pass.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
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

    final highlight = c.textDisabled.withValues(alpha: 0.55);

    return AnimatedBuilder(
      animation: _sweep,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          // A narrow band of light travelling across a dim base. The stops
          // move from fully off-screen left to fully off-screen right, so the
          // sweep never pops in or out at an edge.
          colors: [Colors.transparent, highlight, Colors.transparent],
          stops: const [0.0, 0.5, 1.0],
          transform: _SweepTransform(_sweep.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

/// Slides the gradient from one full width left of the box to one full width
/// right of it.
class _SweepTransform extends GradientTransform {
  const _SweepTransform(this.progress);

  final double progress;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
}

/// One grey block standing in for a line of text or a thumbnail.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({super.key, this.width, this.height = 12, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.c.textDisabled.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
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

  final int rows;
  final bool hasThumb;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    if (hasThumb) ...[
                      const SkeletonBar(width: 40, height: 40, radius: 8),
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
                          const SizedBox(height: 7),
                          SkeletonBar(
                            width: [90.0, 70.0, 110.0][i % 3],
                            height: 10,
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
                    SkeletonBar(width: [84.0, 64.0, 104.0][i % 3], height: 11),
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
                    const SkeletonBar(width: 76, height: 76, radius: 10),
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
                  height: 10,
                ),
              ),
              const SizedBox(height: 8),
              const SkeletonBar(height: 48, radius: 10),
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
