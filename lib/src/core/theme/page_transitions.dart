import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// The iPhone's push: the new page comes in from the right over the old one,
/// which gives way at a third of the speed, and both follow the finger on the
/// way back. A page opened as a dialog rises from the bottom instead.
///
/// The motion is Flutter's own; the gesture is ours for its wider edge.
class PushPageTransitionsBuilder extends PageTransitionsBuilder {
  const PushPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 360);

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Mid-drag the page must stay under the finger, so the curves are dropped.
    final dragging = route?.popGestureInProgress ?? false;

    // Asked for less motion: a plain fade.
    if (context != null &&
        MediaQuery.disableAnimationsOf(context) &&
        !dragging) {
      return FadeTransition(opacity: animation, child: child);
    }

    if (route?.fullscreenDialog ?? false) {
      return CupertinoFullscreenDialogTransition(
        primaryRouteAnimation: animation,
        secondaryRouteAnimation: secondaryAnimation,
        linearTransition: dragging,
        child: child,
      );
    }

    return CupertinoPageTransition(
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: dragging,
      child: route == null
          ? child
          : _EdgeBackGesture(route: route, child: child),
    );
  }
}

/// Left-edge drag that drives the route's own transition controller backwards
/// and pops at the end — a condensed copy of Flutter's private
/// `_CupertinoBackGestureDetector`, kept because the real one cannot be reused
/// outside a Cupertino transition.
class _EdgeBackGesture<T> extends StatefulWidget {
  const _EdgeBackGesture({required this.route, required this.child});

  final PageRoute<T> route;
  final Widget child;

  @override
  State<_EdgeBackGesture<T>> createState() => _EdgeBackGestureState<T>();
}

class _EdgeBackGestureState<T> extends State<_EdgeBackGesture<T>> {
  // iOS's own strip is 20; a thumb reaching across a 6" phone one-handed
  // misses it often enough that the gesture feels unreliable, and nothing in
  // this app scrolls horizontally against the left edge of a pushed screen.
  static const _edgeWidth = 36.0;
  static const _minFlingVelocity = 1.0; // screen widths per second
  static const _settle = Duration(milliseconds: 350);
  static const _curve = Curves.fastEaseInToSlowEaseOut;

  late final HorizontalDragGestureRecognizer _recognizer =
      HorizontalDragGestureRecognizer(debugOwner: this)
        ..onStart = _onStart
        ..onUpdate = _onUpdate
        ..onEnd = _onEnd
        ..onCancel = () => _onEnd(null);

  /// Non-null only between drag start and drag end.
  AnimationController? _dragging;

  AnimationController? get _controller =>
      // ignore: invalid_use_of_protected_member
      widget.route.controller;

  NavigatorState? get _navigator => widget.route.navigator;

  @override
  void dispose() {
    _recognizer.dispose();
    if (_dragging != null) {
      // Disposed mid-drag: the navigator would stay stuck in gesture mode.
      final navigator = _navigator;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator?.mounted ?? false) navigator!.didStopUserGesture();
      });
      _dragging = null;
    }
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent e) {
    if (widget.route.popGestureEnabled && _controller != null) {
      _recognizer.addPointer(e);
    }
  }

  double _logical(double v) =>
      Directionality.of(context) == TextDirection.rtl ? -v : v;

  void _onStart(DragStartDetails _) {
    _dragging = _controller;
    _navigator?.didStartUserGesture();
  }

  void _onUpdate(DragUpdateDetails d) {
    final c = _dragging;
    if (c == null) return;
    c.value -= _logical(d.primaryDelta! / context.size!.width);
  }

  void _onEnd(DragEndDetails? d) {
    final c = _dragging;
    _dragging = null;
    if (c == null) return;

    final velocity = d == null
        ? 0.0
        : _logical(d.velocity.pixelsPerSecond.dx / context.size!.width);
    final isCurrent = widget.route.isCurrent;

    final bool back;
    if (!isCurrent) {
      // Popped programmatically mid-drag: finish whichever way the stack went.
      back = widget.route.isActive;
    } else if (velocity.abs() >= _minFlingVelocity) {
      back = velocity <= 0;
    } else {
      back = c.value > 0.5;
    }

    if (back) {
      c.animateTo(1.0, duration: _settle, curve: _curve);
    } else {
      if (isCurrent) {
        HapticFeedback.lightImpact();
        _navigator?.pop();
      }
      // The pop may have finished inline, with nothing left to animate.
      if (c.isAnimating) {
        c.animateBack(0.0, duration: _settle, curve: _curve);
      }
    }

    if (c.isAnimating) {
      // Hold the gesture flag until the fling lands, so the curves above don't
      // snap back in mid-flight.
      void onStatus(AnimationStatus _) {
        _navigator?.didStopUserGesture();
        c.removeStatusListener(onStatus);
      }

      c.addStatusListener(onStatus);
    } else {
      _navigator?.didStopUserGesture();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          // Wider where a notch eats into the edge, as iOS does.
          width: math.max(MediaQuery.paddingOf(context).left, _edgeWidth),
          child: Listener(
            onPointerDown: _onPointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}
