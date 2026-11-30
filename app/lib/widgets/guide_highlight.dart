import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Accessibility guide: finds a button by its ACCESSIBLE NAME in Flutter's accessibility
/// (semantics) tree, the same tree screen readers use, and draws a pulsing ring plus a
/// "👇 Yahan dabaiye" tag over it. No hard-coded positions: if the layout changes or the
/// screen scrolls, the ring follows the button. Taps go straight through to the button.
///
/// Works on web and Android. [targetLabel] null = no highlight.
class GuideHighlight extends StatefulWidget {
  const GuideHighlight({
    super.key,
    required this.child,
    required this.targetLabel,
    this.tag = '👇 Yahan dabaiye',
  });

  final Widget child;
  final String? targetLabel;
  final String tag;

  /// Global (logical pixel) rect of the visible node whose accessible name (label or tooltip)
  /// is [name]. Exact names win over partial ones; among those, the smallest node wins
  /// (the button itself, not a container around it). null = not on screen.
  static Rect? findByAccessibleName(String name) {
    final target = _norm(name);
    if (target.isEmpty) return null;
    for (final view in RendererBinding.instance.renderViews) {
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      if (root == null) continue;
      final exact = <SemanticsNode>[];
      final partial = <SemanticsNode>[];
      void visit(SemanticsNode node) {
        if (!node.isInvisible && node != root) {
          final data = node.getSemanticsData();
          final names = [_norm(data.label), _norm(data.tooltip)];
          if (names.contains(target)) {
            exact.add(node);
          } else if (names.any((n) => n.isNotEmpty && n.contains(target))) {
            partial.add(node);
          }
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(root);
      final hits = exact.isNotEmpty ? exact : partial;
      if (hits.isEmpty) continue;
      hits.sort((a, b) => _area(a.rect).compareTo(_area(b.rect)));
      return _globalRect(hits.first, view.flutterView.devicePixelRatio);
    }
    return null;
  }

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  static double _area(Rect r) => r.width * r.height;

  /// Node rect in logical screen coordinates: apply EVERY transform up to the screen (the
  /// result is in physical pixels), then divide by the pixel ratio. Same method Flutter's own
  /// accessibility checks use; it does not depend on which node holds the pixel-ratio scale.
  static Rect _globalRect(SemanticsNode node, double devicePixelRatio) {
    var rect = node.rect;
    SemanticsNode? n = node;
    while (n != null) {
      final t = n.transform;
      if (t != null) rect = MatrixUtils.transformRect(t, rect);
      n = n.parent;
    }
    final r = devicePixelRatio <= 0 ? 1.0 : devicePixelRatio;
    return Rect.fromLTRB(rect.left / r, rect.top / r, rect.right / r, rect.bottom / r);
  }

  @override
  State<GuideHighlight> createState() => _GuideHighlightState();
}

class _GuideHighlightState extends State<GuideHighlight> with SingleTickerProviderStateMixin {
  final _stackKey = GlobalKey();
  SemanticsHandle? _semantics;
  Timer? _timer;
  Rect? _rect; // ring position in this widget's coordinates
  String? _loggedFor;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    // Build the accessibility tree even when no screen reader is on (on web it is off by default).
    _semantics = SemanticsBinding.instance.ensureSemantics();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _locate());
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void didUpdateWidget(GuideHighlight old) {
    super.didUpdateWidget(old);
    if (old.targetLabel != widget.targetLabel) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
    }
  }

  void _locate() {
    if (!mounted) return;
    final label = widget.targetLabel;
    Rect? local;
    if (label != null) {
      final global = GuideHighlight.findByAccessibleName(label);
      final box = _stackKey.currentContext?.findRenderObject();
      if (global != null && box is RenderBox && box.attached) {
        local = box.globalToLocal(global.topLeft) & global.size;
      }
      if (kDebugMode && _loggedFor != '$label:${local != null}') {
        _loggedFor = '$label:${local != null}';
        debugPrint('[Saathi] guide: "$label" ${local != null ? 'found in accessibility tree' : 'not found yet'}');
      }
    }
    if (local != _rect) setState(() => _rect = local);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _semantics?.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rect = _rect;
    return Stack(
      key: _stackKey,
      clipBehavior: Clip.none,
      children: [
        widget.child,
        if (rect != null)
          Positioned.fill(
            child: IgnorePointer(   // taps reach the real button underneath
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) {
                  final grow = 6 + 8 * _pulse.value;
                  final ring = rect.inflate(grow);
                  final tagAbove = rect.top > 56;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fromRect(
                        key: const ValueKey('guide-ring'),
                        rect: ring,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(ring.shortestSide / 2),
                            border: Border.all(color: const Color(0xFFFFB020), width: 4),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFFB020).withValues(alpha: 0.35 + 0.35 * _pulse.value),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        key: const ValueKey('guide-tag'),
                        left: rect.center.dx - 90,
                        width: 180,
                        top: tagAbove ? ring.top - 46 : ring.bottom + 8,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFB020),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8)],
                            ),
                            child: Text(
                              widget.tag,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2B1A00),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
