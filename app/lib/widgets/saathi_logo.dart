import 'package:flutter/material.dart';

import '../theme/saathi_theme.dart';

enum LogoSize { sm, md, lg }

/// The watercolour logo, recoloured to silver-white with the same colour
/// matrix as the React SVG filter (white background -> transparent).
/// Long-press opens the hidden debug switcher.
///
/// Put the AI Studio logo PNG at assets/images/saathi_logo.png
/// (in the export: public/assets/aistudio/Pink_and_Cream_..._51ba3ac0.png).
class SaathiLogo extends StatelessWidget {
  const SaathiLogo({super.key, this.size = LogoSize.md, this.onLongPress, this.semanticLabel});

  final LogoSize size;
  final VoidCallback? onLongPress;
  final String? semanticLabel;

  // feColorMatrix from SaathiLogo.tsx. Flutter's offsets are 0..255, CSS's are 0..1.
  static const ColorFilter _silver = ColorFilter.matrix(<double>[
    0, 0.14, 0, 0, 214.2, //
    0, 0.12, 0, 0, 221.85, //
    0, 0.08, 0, 0, 234.6, //
    2.8, 0, -2.8, 0, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final (dim, pad) = switch (size) {
      LogoSize.lg => (96.0, 14.0),
      LogoSize.sm => (40.0, 6.0),
      LogoSize.md => (48.0, 8.0),
    };

    return Semantics(
      label: semanticLabel ?? 'Digital Saathi logo',
      button: onLongPress != null,
      onLongPress: onLongPress,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          width: dim,
          height: dim,
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: SaathiColors.glass.op(0.45),
            border: Border.all(color: SaathiColors.white.op(0.25)),
            boxShadow: [BoxShadow(color: Colors.black.op(0.28), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: ColorFiltered(
            colorFilter: _silver,
            child: Image.asset(
              'assets/images/saathi_logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                Icons.spa_outlined,
                color: const Color(0xFFEEF3F8),
                size: dim * 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
