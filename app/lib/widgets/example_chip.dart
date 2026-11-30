import 'package:flutter/material.dart';

import '../theme/saathi_theme.dart';

/// "Aise boliye:" example pill. Tapping speaks the example and opens the mic;
/// it never runs the task itself.
class ExampleChip extends StatelessWidget {
  const ExampleChip({super.key, required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [BoxShadow(color: Colors.black.op(0.14), blurRadius: 14, offset: const Offset(0, 4))],
        ),
        child: Material(
          color: SaathiColors.white.op(0.12),
          shape: StadiumBorder(side: BorderSide(color: SaathiColors.white.op(0.28))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: st(22, weight: FontWeight.w500, height: 1.3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
