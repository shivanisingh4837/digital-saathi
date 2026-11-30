import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// All colours from the AI Studio design (index.css + components).
class SaathiColors {
  static const backdrop = Color(0xFF0D1118); // outside the 480px frame (web)
  static const canvas = Color(0xFF070A0F); // aurora base
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF0E131B); // text on white buttons
  static const inkDeep = Color(0xFF11151B);
  static const saffron = Color(0xFFE8A33D);
  static const amberSoft = Color(0xFFFFCA7A);
  static const sky = Color(0xFF7DD3FC);
  static const skyBright = Color(0xFF5BC2F4);
  static const blue = Color(0xFF2B95D6);
  static const danger = Color(0xFF9E352E);
  static const brick = Color(0xFFB23A2E); // beacon ring
  static const errorRed = Color(0xFFA1261C);
  static const glass = Color(0xFF0C1018);
  static const debugPanel = Color(0xFF10151F);

  // Native Messages lesson mockup colours
  static const phoneBody = Color(0xFF1A1D1C);
  static const phoneNotch = Color(0xFF0C0E0D);
  static const phoneScreen = Color(0xFFFBF9F5);
  static const phoneHome = Color(0xFFF3F0EA);
  static const appTile = Color(0xFFE2DDD3);
  static const chatBg = Color(0xFFF3EFE8);
  static const rowSoft = Color(0xFFF8FAF9);
  static const rowSelected = Color(0xFFEEF6F4);
  static const rowMuted = Color(0xFFF7F5F0);
  static const avatarMuted = Color(0xFFDCD6CA);
  static const textDark = Color(0xFF1C1C1C);
  static const textGrey = Color(0xFF4A4A4A);
}

extension Op on Color {
  /// CSS-style opacity helper: `Colors.white.op(0.25)` == rgba(255,255,255,0.25)
  Color op(double o) => withAlpha((o.clamp(0.0, 1.0) * 255).round());
}

const List<Shadow> kTextShadow = [
  Shadow(color: Color(0x73000000), blurRadius: 12, offset: Offset(0, 2)),
];

/// Mukta (supports Hindi + Latin), as in index.html.
TextStyle st(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = SaathiColors.white,
  double height = 1.35,
  List<Shadow>? shadows,
  double? letterSpacing,
}) =>
    GoogleFonts.mukta(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      shadows: shadows,
      letterSpacing: letterSpacing,
    );

ThemeData buildSaathiTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: SaathiColors.backdrop,
    colorScheme: const ColorScheme.dark(
      primary: SaathiColors.white,
      secondary: SaathiColors.saffron,
      surface: SaathiColors.canvas,
      error: SaathiColors.danger,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.muktaTextTheme(base.textTheme).apply(
      bodyColor: SaathiColors.white,
      displayColor: SaathiColors.white,
    ),
  );
}

/// Full-screen glow used by both backgrounds.
Widget _glow(Alignment center, Color color, double radius) => Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [color, color.withAlpha(0)],
          ),
        ),
      ),
    );

/// `.saathi-aurora-bg`: obsidian + saffron/amber + sapphire aurora (inside the frame).
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: SaathiColors.canvas),
        _glow(const Alignment(-0.64, 0.64), const Color.fromRGBO(22, 116, 178, 0.48), 0.85),
        _glow(const Alignment(0.48, 0.76), const Color.fromRGBO(232, 136, 40, 0.72), 0.95),
        _glow(const Alignment(0.72, -0.52), const Color.fromRGBO(232, 118, 36, 0.52), 0.8),
        _glow(const Alignment(-0.70, -0.64), const Color.fromRGBO(26, 124, 196, 0.62), 0.85),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.46, 1],
              colors: [
                Color.fromRGBO(7, 10, 15, 0.56),
                Color.fromRGBO(7, 10, 15, 0.18),
                Color.fromRGBO(7, 10, 15, 0.52),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// `.saathi-studio-backdrop`: what you see around the frame on a laptop.
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: SaathiColors.backdrop),
        _glow(const Alignment(-0.56, -0.6), const Color.fromRGBO(232, 134, 42, 0.16), 0.9),
        _glow(const Alignment(0.56, 0.64), const Color.fromRGBO(28, 128, 196, 0.16), 0.9),
        child,
      ],
    );
  }
}
