import 'package:flutter/material.dart';

import '../theme/saathi_theme.dart';
import 'loop.dart';

/// Floating headline: what Saathi is saying right now (also spoken aloud).
class SpeechCard extends StatelessWidget {
  const SpeechCard({super.key, required this.text, this.isActiveVoice = false});
  final String text;
  final bool isActiveVoice;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: st(23, weight: FontWeight.w600, shadows: kTextShadow, letterSpacing: -0.3),
              ),
            ),
            if (isActiveVoice) ...[
              const SizedBox(height: 10),
              const WaveBars(
                heights: [8, 14, 10, 14, 8],
                widths: 4,
                gap: 4,
                colors: [
                  SaathiColors.sky,
                  SaathiColors.amberSoft,
                  SaathiColors.white,
                  SaathiColors.amberSoft,
                  SaathiColors.sky,
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Five bars bouncing like `saathiWaveBar` (scaleY 0.4 <-> 1, staggered).
class WaveBars extends StatelessWidget {
  const WaveBars({
    super.key,
    required this.heights,
    required this.colors,
    this.widths = 8,
    this.gap = 8,
  });

  final List<double> heights;
  final List<Color> colors;
  final double widths;
  final double gap;

  static const _delaysMs = [0, 180, 360, 140, 320];

  @override
  Widget build(BuildContext context) {
    final maxH = heights.reduce((a, b) => a > b ? a : b);
    return Loop(
      duration: const Duration(milliseconds: 1300),
      builder: (context, t, _) => SizedBox(
        height: maxH,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < heights.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Builder(builder: (_) {
                final k = pingPong(t, delay: _delaysMs[i % _delaysMs.length] / 1300);
                return Opacity(
                  opacity: lerpD(0.55, 1, k),
                  child: Container(
                    width: widths,
                    height: heights[i] * lerpD(0.4, 1, k),
                    decoration: BoxDecoration(
                      color: colors[i % colors.length],
                      borderRadius: BorderRadius.circular(widths),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
