import 'package:flutter/material.dart';

import '../theme/saathi_theme.dart';

enum SaathiButtonVariant { primary, saffron, outlined, text, danger }

/// Pill button: always icon + text label, >= 56dp tall.
class SaathiButton extends StatefulWidget {
  const SaathiButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.variant = SaathiButtonVariant.primary,
    this.semanticLabel,
    this.fullWidth = true,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final SaathiButtonVariant variant;
  final String? semanticLabel;
  final bool fullWidth;
  final bool compact; // small header "Ruko"

  @override
  State<SaathiButton> createState() => _SaathiButtonState();
}

class _SaathiButtonState extends State<SaathiButton> {
  bool _down = false;

  ({Color bg, Color fg, Color? border, List<BoxShadow> shadow}) get _style {
    switch (widget.variant) {
      case SaathiButtonVariant.primary:
        return (
          bg: SaathiColors.white,
          fg: SaathiColors.ink,
          border: null,
          shadow: [BoxShadow(color: SaathiColors.white.op(0.28), blurRadius: 24)],
        );
      case SaathiButtonVariant.saffron:
        return (
          bg: SaathiColors.saffron,
          fg: SaathiColors.inkDeep,
          border: null,
          shadow: [BoxShadow(color: SaathiColors.saffron.op(0.38), blurRadius: 22, offset: const Offset(0, 8))],
        );
      case SaathiButtonVariant.outlined:
        return (
          bg: SaathiColors.glass.op(0.36),
          fg: SaathiColors.white,
          border: SaathiColors.white.op(0.28),
          shadow: [BoxShadow(color: Colors.black.op(0.18), blurRadius: 18, offset: const Offset(0, 6))],
        );
      case SaathiButtonVariant.text:
        return (
          bg: SaathiColors.white.op(0.10),
          fg: SaathiColors.white,
          border: SaathiColors.white.op(0.20),
          shadow: const [],
        );
      case SaathiButtonVariant.danger:
        return (
          bg: SaathiColors.danger.op(0.88),
          fg: SaathiColors.white,
          border: SaathiColors.white.op(0.25),
          shadow: [BoxShadow(color: SaathiColors.danger.op(0.32), blurRadius: 18, offset: const Offset(0, 6))],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _style;
    final enabled = widget.onPressed != null;
    final minH = widget.compact ? 42.0 : 56.0;
    final fontSize = widget.compact ? 16.0 : 19.0;
    final shape = StadiumBorder(
      side: s.border == null ? BorderSide.none : BorderSide(color: s.border!, width: 1),
    );

    final content = Row(
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(widget.icon, size: widget.compact ? 18 : 22, color: s.fg),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: st(fontSize, weight: FontWeight.w600, color: s.fg, height: 1.2),
          ),
        ),
      ],
    );

    final button = AnimatedScale(
      scale: _down ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: enabled ? s.shadow : const [],
        ),
        child: Material(
          color: s.bg,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minH),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 16 : 24,
                  vertical: widget.compact ? 6 : 12,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: widget.fullWidth ? SizedBox(width: double.infinity, child: button) : button,
      ),
    );
  }
}
