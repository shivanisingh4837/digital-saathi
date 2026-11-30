import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Repeating animation that hands its builder a value t in [0, 1).
/// Used for every CSS `@keyframes ... infinite` in the design.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.duration, required this.builder, this.child});
  final Duration duration;
  final Widget Function(BuildContext context, double t, Widget? child) builder;
  final Widget? child;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)..repeat();

  @override
  void didUpdateWidget(covariant Loop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _c
        ..duration = widget.duration
        ..repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respect "reduce motion" like the CSS prefers-reduced-motion block.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.builder(context, 0, widget.child);
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (ctx, child) => widget.builder(ctx, _c.value, child),
    );
  }
}

/// 0 -> 1 -> 0 over one loop, eased (CSS "0%,100% {a} 50% {b} ease-in-out").
double pingPong(double t, {double delay = 0}) {
  final p = (t - delay) % 1.0;
  return 0.5 - 0.5 * math.cos(2 * math.pi * p);
}

double lerpD(double a, double b, double t) => a + (b - a) * t;
