import 'package:flutter/material.dart';

import '../strings_hi.dart';
import '../theme/saathi_theme.dart';
import 'loop.dart';

/// Smartphone preview of the built-in Messages app for the guided lesson.
class PhoneStepMockup extends StatelessWidget {
  const PhoneStepMockup({super.key, required this.step});
  final LessonStepCopy step;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: step.semanticsLabel,
      excludeSemantics: true,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 316),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: SaathiColors.phoneBody,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: SaathiColors.white.op(0.10)),
            boxShadow: const [
              BoxShadow(color: Color.fromRGBO(16, 24, 22, 0.28), blurRadius: 48, offset: Offset(0, 22), spreadRadius: -12),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Dynamic-island notch
              Container(
                width: 80,
                height: 16,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(color: SaathiColors.phoneNotch, borderRadius: BorderRadius.circular(999)),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(color: Color(0xFF24322F), shape: BoxShape.circle),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 260),
                  child: ColoredBox(
                    color: SaathiColors.phoneScreen,
                    child: switch (step.screenTarget) {
                      ScreenTarget.icon => const _HomeIcons(),
                      ScreenTarget.newChat => const _ChatList(),
                      ScreenTarget.contact => const _PickContact(),
                      ScreenTarget.input => const _ChatScreen(highlightSend: false),
                      ScreenTarget.send => const _ChatScreen(highlightSend: true),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pulsing ring drawn around a target (`saathiRingFocus`, 2.2s).
class BeaconRing extends StatelessWidget {
  const BeaconRing({super.key, required this.child, this.inset = 10, this.radius});
  final Widget child;
  final double inset;
  final double? radius; // null = circle

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          left: -inset,
          top: -inset,
          right: -inset,
          bottom: -inset,
          child: IgnorePointer(
            child: Loop(
              duration: const Duration(milliseconds: 2200),
              builder: (_, t, __) {
                final k = pingPong(t);
                return Opacity(
                  opacity: lerpD(0.95, 0.55, k),
                  child: Transform.scale(
                    scale: lerpD(1, 1.1, k),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
                        borderRadius: radius == null ? null : BorderRadius.circular(radius!),
                        border: Border.all(color: SaathiColors.brick, width: 4),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

Widget _tile(Color c, {Widget? child}) => Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(18),
        boxShadow: c == SaathiColors.skyBright
            ? const [BoxShadow(color: Color.fromRGBO(12, 84, 73, 0.35), blurRadius: 18, offset: Offset(0, 8))]
            : null,
      ),
      child: child,
    );

Widget _avatar(String letter, Color bg, Color fg) => Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(letter, style: st(19, weight: FontWeight.w700, color: fg, height: 1)),
    );

Widget _messagesHeader(String title, List<IconData> icons) => Container(
      color: SaathiColors.skyBright,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(title, style: st(19, weight: FontWeight.w700, height: 1.2))),
          for (final i in icons) ...[
            const SizedBox(width: 12),
            Icon(i, size: 20, color: SaathiColors.white.op(0.85)),
          ],
        ],
      ),
    );

class _HomeIcons extends StatelessWidget {
  const _HomeIcons();

  @override
  Widget build(BuildContext context) {
    final grey = _tile(SaathiColors.appTile);
    return Container(
      color: SaathiColors.phoneHome,
      constraints: const BoxConstraints(minHeight: 260),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('9:30', style: st(18, weight: FontWeight.w600, color: SaathiColors.textDark.op(0.7))),
              Text('5G', style: st(18, weight: FontWeight.w600, color: SaathiColors.textDark.op(0.7))),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              grey,
              BeaconRing(
                inset: 12,
                child: _tile(SaathiColors.skyBright,
                    child: const Icon(Icons.chat_bubble_outline, size: 32, color: SaathiColors.white)),
              ),
              grey,
            ],
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [grey, grey, grey]),
          const SizedBox(height: 20),
          Text('Messages', style: st(19, weight: FontWeight.w700, color: SaathiColors.skyBright)),
        ],
      ),
    );
  }
}

class _ChatList extends StatelessWidget {
  const _ChatList();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SaathiColors.white,
      constraints: const BoxConstraints(minHeight: 260),
      child: Column(
        children: [
          _messagesHeader('Messages', const [Icons.search]),
          SizedBox(
            height: 210,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _row(_avatar('R', SaathiColors.skyBright, SaathiColors.white), 'Beta (Rohan)',
                          bg: SaathiColors.rowSoft),
                      const SizedBox(height: 10),
                      _row(_avatar('P', SaathiColors.saffron, SaathiColors.textDark), 'Beti (Priya)'),
                    ],
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: BeaconRing(
                    inset: 10,
                  child: _tile(SaathiColors.skyBright,
                        child: const Icon(Icons.chat_bubble_outline, size: 28, color: SaathiColors.white)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Widget avatar, String name, {Color? bg}) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          avatar,
          const SizedBox(width: 12),
          Text(name, style: st(19, weight: FontWeight.w600, color: SaathiColors.textDark)),
        ]),
      );
}

class _PickContact extends StatelessWidget {
  const _PickContact();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SaathiColors.white,
      constraints: const BoxConstraints(minHeight: 260),
      child: Column(
        children: [
          _messagesHeader('Naya sandesh', const [Icons.search]),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BeaconRing(
                  inset: 6,
                  radius: 20,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SaathiColors.rowSelected,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(children: [
                      _avatar('R', SaathiColors.skyBright, SaathiColors.white),
                      const SizedBox(width: 12),
                      Text('Beta (Rohan)', style: st(20, weight: FontWeight.w700, color: SaathiColors.textDark)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SaathiColors.rowMuted,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(children: [
                    _avatar('S', SaathiColors.avatarMuted, SaathiColors.textDark),
                    const SizedBox(width: 12),
                    Text('Dr. Sharma', style: st(19, color: SaathiColors.textGrey)),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatScreen extends StatelessWidget {
  const _ChatScreen({required this.highlightSend});
  final bool highlightSend;

  @override
  Widget build(BuildContext context) {
    final inputPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: SaathiColors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Text(
        highlightSend ? 'Theek hoon beta' : 'Message likhein...',
        style: st(18,
            weight: highlightSend ? FontWeight.w500 : FontWeight.w400,
            color: highlightSend ? SaathiColors.textDark : SaathiColors.textGrey),
      ),
    );

    final sendButton = Container(
      width: highlightSend ? 48 : 44,
      height: highlightSend ? 48 : 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlightSend ? SaathiColors.skyBright : SaathiColors.skyBright.op(0.45),
      ),
      child: Icon(Icons.send, size: highlightSend ? 24 : 20, color: SaathiColors.white),
    );

    return Container(
      color: SaathiColors.chatBg,
      constraints: const BoxConstraints(minHeight: 260),
      child: Column(
        children: [
          _messagesHeader('Beta (Rohan)', const [Icons.call_outlined]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: const BoxDecoration(
                    color: SaathiColors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Namaste papa!', style: st(18, color: SaathiColors.textDark)),
                    const SizedBox(width: 8),
                    const Icon(Icons.done_all, size: 16, color: SaathiColors.skyBright),
                  ]),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: highlightSend ? inputPill : BeaconRing(inset: 6, radius: 999, child: inputPill),
                    ),
                    const SizedBox(width: 10),
                    highlightSend ? BeaconRing(inset: 8, child: sendButton) : sendButton,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
