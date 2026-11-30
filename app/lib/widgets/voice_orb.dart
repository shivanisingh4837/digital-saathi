import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/saathi_theme.dart';
import 'loop.dart';
import 'speech_card.dart';

enum OrbMode { idle, listening, thinking }

/// One morph keyframe: CSS border-radius "h1 h2 h3 h4 / v1 v2 v3 v4" in %,
/// plus scale and rotation (degrees).
class _Frame {
  const _Frame(this.at, this.h, this.v, this.scale, [this.rot = 0]);
  final double at;
  final List<double> h; // tl, tr, br, bl (% of width)
  final List<double> v; // tl, tr, br, bl (% of height)
  final double scale;
  final double rot;
}

const _circle = [50.0, 50.0, 50.0, 50.0];

// saathiOrbMorphListening (2.8s)
const _listeningFrames = [
  _Frame(0, [45, 55, 42, 58], [56, 42, 58, 44], 1.02),
  _Frame(0.33, [58, 42, 54, 46], [44, 58, 42, 56], 1.06),
  _Frame(0.66, [42, 58, 48, 52], [52, 46, 54, 48], 0.99),
  _Frame(1, [45, 55, 42, 58], [56, 42, 58, 44], 1.02),
];

// saathiOrbMorphThinking (2.2s)
const _thinkingFrames = [
  _Frame(0, [36, 64, 38, 62], [62, 38, 64, 36], 0.98, 0),
  _Frame(0.5, [62, 38, 64, 36], [36, 64, 38, 62], 1.04, 12),
  _Frame(1, [36, 64, 38, 62], [62, 38, 64, 36], 0.98, 0),
];

/// The glowing 3D glass orb (VoiceOrb.tsx). Idle: breathes. Listening/thinking:
/// morphs into a soft blob, shows wave bars or three dots.
class VoiceOrb extends StatelessWidget {
  const VoiceOrb({super.key, this.mode = OrbMode.idle, this.onTap, this.semanticLabel});

  final OrbMode mode;
  final VoidCallback? onTap;
  final String? semanticLabel;

  static const double _outer = 196;
  static const double _inner = 166;

  Duration get _duration => switch (mode) {
        OrbMode.idle => const Duration(seconds: 4),
        OrbMode.listening => const Duration(milliseconds: 2800),
        OrbMode.thinking => const Duration(milliseconds: 2200),
      };

  ({List<double> h, List<double> v, double scale, double rot}) _shape(double t) {
    if (mode == OrbMode.idle) {
      return (h: _circle, v: _circle, scale: lerpD(1, 1.035, pingPong(t)), rot: 0);
    }
    final frames = mode == OrbMode.listening ? _listeningFrames : _thinkingFrames;
    var i = 0;
    while (i < frames.length - 2 && t > frames[i + 1].at) {
      i++;
    }
    final a = frames[i], b = frames[i + 1];
    final k = Curves.easeInOut.transform(((t - a.at) / (b.at - a.at)).clamp(0.0, 1.0));
    return (
      h: List.generate(4, (j) => lerpD(a.h[j], b.h[j], k)),
      v: List.generate(4, (j) => lerpD(a.v[j], b.v[j], k)),
      scale: lerpD(a.scale, b.scale, k),
      rot: lerpD(a.rot, b.rot, k),
    );
  }

  BorderRadius _radius(List<double> h, List<double> v, double size) {
    Radius r(int j) => Radius.elliptical(size * h[j] / 100, size * v[j] / 100);
    return BorderRadius.only(topLeft: r(0), topRight: r(1), bottomRight: r(2), bottomLeft: r(3));
  }

  @override
  Widget build(BuildContext context) {
    final auraColor = switch (mode) {
      OrbMode.listening => SaathiColors.saffron.op(0.45),
      OrbMode.thinking => SaathiColors.blue.op(0.40),
      OrbMode.idle => SaathiColors.saffron.op(0.25),
    };
    final animatedAura = mode != OrbMode.idle;

    final orb = SizedBox(
      width: _outer,
      height: _outer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ambient outer aura (blur-2xl)
          Loop(
            duration: const Duration(milliseconds: 2600),
            builder: (_, t, __) {
              final k = animatedAura ? pingPong(t) : 0.0;
              return Transform.scale(
                scale: animatedAura ? lerpD(0.98, 1.1, k) : 1,
                child: Opacity(
                  opacity: animatedAura ? lerpD(0.5, 0.9, k) : 1,
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: Container(
                      width: _outer - 8,
                      height: _outer - 8,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: auraColor),
                    ),
                  ),
                ),
              );
            },
          ),
          // Morphing rim + glass core
          Loop(
            duration: _duration,
            builder: (_, t, __) {
              final s = _shape(t);
              final radius = _radius(s.h, s.v, _inner);
              return Transform.rotate(
                angle: s.rot * math.pi / 180,
                child: Transform.scale(
                  scale: s.scale,
                  child: Container(
                    width: _inner,
                    height: _inner,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: const SweepGradient(
                        transform: GradientRotation(-50 * math.pi / 180), // CSS "from 40deg"
                        colors: [
                          Color.fromRGBO(255, 184, 92, 0.95),
                          Color.fromRGBO(255, 118, 42, 0.40),
                          Color.fromRGBO(14, 20, 30, 0.35),
                          Color.fromRGBO(56, 189, 248, 0.95),
                          Color.fromRGBO(255, 184, 92, 0.95),
                        ],
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color.fromRGBO(232, 138, 46, 0.30), blurRadius: 46),
                        BoxShadow(color: Color.fromRGBO(42, 154, 224, 0.28), blurRadius: 42),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
                      child: _GlassCore(mode: mode),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(label: semanticLabel, liveRegion: mode != OrbMode.idle, child: orb);
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap, child: orb),
      ),
    );
  }
}

/// `.saathi-orb-shell`: obsidian sphere with amber + blue refraction.
class _GlassCore extends StatelessWidget {
  const _GlassCore({required this.mode});
  final OrbMode mode;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.08, -0.08),
              radius: 0.75,
              stops: [0.34, 0.7, 1],
              colors: [Color(0xFF05070B), Color(0xFF0B1018), Color(0xFF141C28)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.48, 0.48),
              radius: 0.85,
              stops: [0, 0.5, 1],
              colors: [
                Color.fromRGBO(52, 178, 242, 0.82),
                Color.fromRGBO(18, 104, 178, 0.38),
                Color.fromRGBO(18, 104, 178, 0),
              ],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.44, -0.44),
              radius: 0.85,
              stops: [0, 0.48, 1],
              colors: [
                Color.fromRGBO(255, 168, 68, 0.85),
                Color.fromRGBO(224, 102, 24, 0.42),
                Color.fromRGBO(224, 102, 24, 0),
              ],
            ),
          ),
        ),
        // Inner rim light (stands in for the CSS inset shadows)
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              radius: 0.5,
              stops: const [0.82, 1],
              colors: [Colors.transparent, const Color.fromRGBO(255, 224, 178, 0.18)],
            ),
          ),
        ),
        // Glossy glass arc, top-left
        Positioned(
          top: 10,
          left: 20,
          right: 28,
          height: 36,
          child: Transform.rotate(
            angle: -12 * math.pi / 180,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: SaathiColors.white.op(0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        if (mode == OrbMode.listening)
          const Center(
            child: WaveBars(
              heights: [20, 36, 28, 36, 20],
              widths: 8,
              gap: 8,
              colors: [
                Color(0xE6FFFFFF),
                SaathiColors.saffron,
                Color(0xE6FFFFFF),
                SaathiColors.skyBright,
                Color(0xE6FFFFFF),
              ],
            ),
          ),
        if (mode == OrbMode.thinking) const Center(child: ThinkingDots()),
      ],
    );
  }
}

/// Three breathing dots (`saathiDotBreath`, 1.5s, 240ms stagger).
class ThinkingDots extends StatelessWidget {
  const ThinkingDots({super.key});

  static const _colors = [SaathiColors.white, SaathiColors.saffron, SaathiColors.skyBright];

  double _k(double t, double delay) {
    final p = (t - delay) % 1.0;
    if (p < 0.4) return Curves.easeInOut.transform(p / 0.4);
    if (p < 0.8) return 1 - Curves.easeInOut.transform((p - 0.4) / 0.4);
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Loop(
      duration: const Duration(milliseconds: 1500),
      builder: (_, t, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Builder(builder: (_) {
              final k = _k(t, i * 240 / 1500);
              return Opacity(
                opacity: lerpD(0.3, 1, k),
                child: Transform.scale(
                  scale: lerpD(0.84, 1.15, k),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _colors[i]),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
