import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DemoColors {
  const DemoColors._();
  static const messages = Color(0xff1a8f6b);
  static const dialer = Color(0xff2463a8);
  static const callGreen = Color(0xff20a464);
  static const endRed = Color(0xffd93838);
  static const ink = Color(0xff1f2d2b);
  static const muted = Color(0xff5f6f6c);
  static const demoAmber = Color(0xfff6dfb5);
  static const demoAmberInk = Color(0xff5a421f);
}

ThemeData demoTheme(Color seed) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed),
      scaffoldBackgroundColor: const Color(0xfff7f9f8),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(fontSize: 18),
        bodyMedium: TextStyle(fontSize: 16),
      ),
    );

/// Leaves this demo app and returns to whoever opened it (Digital Saathi).
void backToSaathi() => SystemNavigator.pop();

/// Amber strip so nobody mistakes the demo for the real phone app.
class DemoStrip extends StatelessWidget {
  const DemoStrip({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: DemoColors.demoAmber,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: const Text(
          'DEMO — koi asli SMS ya call nahi hota',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: DemoColors.demoAmberInk),
        ),
      );
}

/// Shows that Digital Saathi opened this app.
class FromSaathiChip extends StatelessWidget {
  const FromSaathiChip({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xffe6f3ef),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xffb9ddd1)),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.record_voice_over_rounded, size: 16, color: DemoColors.messages),
          SizedBox(width: 6),
          Text('Digital Saathi ne khola',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: DemoColors.messages)),
        ]),
      );
}

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({super.key, required this.label, required this.color, this.radius = 22});
  final String label;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    final letter = trimmed.isEmpty || trimmed.startsWith('+') || int.tryParse(trimmed[0]) != null
        ? null
        : trimmed[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.15),
      child: letter == null
          ? Icon(Icons.person_rounded, color: color, size: radius)
          : Text(letter, style: TextStyle(fontSize: radius * 0.9, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

/// Big, clear button used on "done" screens.
class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.icon, required this.onPressed, this.color});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 58,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      );
}
