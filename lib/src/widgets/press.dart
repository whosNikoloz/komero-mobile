import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Gives under the finger: smaller the instant it is touched, back when it is
/// let go or when the touch turns into a scroll. Only the look; the tap itself
/// belongs to whatever is inside.
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.scale = 0.96});

  final Widget child;

  /// Closer to 1 the bigger the thing is: a card at 0.9 would lurch.
  final double scale;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  Offset? _down;

  void _set(Offset? down) {
    if (mounted && (down == null) != (_down == null)) {
      setState(() => _down = down);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _set(e.position),
    onPointerMove: (e) {
      if (_down case final down? when (e.position - down).distance > 10) {
        _set(null);
      }
    },
    onPointerUp: (_) => _set(null),
    onPointerCancel: (_) => _set(null),
    child: PressScale(
      pressed: _down != null,
      scale: widget.scale,
      child: widget.child,
    ),
  );
}

/// The motion of [Press], for a control that knows by itself that it is held.
class PressScale extends StatelessWidget {
  const PressScale({
    super.key,
    required this.pressed,
    required this.child,
    this.scale = 0.96,
  });

  final bool pressed;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: pressed && !MediaQuery.disableAnimationsOf(context) ? scale : 1,
    // In at once, out at leisure.
    duration: Duration(milliseconds: pressed ? 80 : 260),
    curve: Curves.easeOutCubic,
    child: child,
  );
}

/// The theme's splash: draws nothing, and gives the phone's key tick when a tap
/// lands. Every button, row and icon in the app makes one of these on touch and
/// confirms it only if the touch became a tap, so a scroll stays silent.
///
/// A handler that also calls [HapticFeedback] itself does so in the same frame,
/// and the two are felt as one.
class TickSplash extends NoSplash {
  TickSplash({
    required super.controller,
    required super.referenceBox,
    required super.color,
    super.onRemoved,
  });

  static const InteractiveInkFeatureFactory splashFactory = _TickFactory();

  @override
  void confirm() {
    HapticFeedback.lightImpact();
    super.confirm();
  }
}

class _TickFactory extends InteractiveInkFeatureFactory {
  const _TickFactory();

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) => TickSplash(
    controller: controller,
    referenceBox: referenceBox,
    color: color,
    onRemoved: onRemoved,
  );
}

/// A switch's handler with the tick of the thing flipping: a switch has no
/// splash for [TickSplash] to ride on.
ValueChanged<bool>? ticked(ValueChanged<bool>? onChanged) => onChanged == null
    ? null
    : (on) {
        HapticFeedback.lightImpact();
        onChanged(on);
      };

/// Every message the app shows is felt as it appears: saved, sent, refused.
/// Firmer than a tap, so an answer is told from the touch that asked for it.
class TickMessenger extends ScaffoldMessenger {
  const TickMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => _TickMessengerState();
}

class _TickMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    HapticFeedback.mediumImpact();

    return super.showSnackBar(
      snackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}

/// Pull to refresh, with the tick that says it took.
class PullRefresh extends StatelessWidget {
  const PullRefresh({super.key, required this.onRefresh, required this.child});

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () {
      HapticFeedback.mediumImpact();

      return onRefresh();
    },
    child: child,
  );
}
