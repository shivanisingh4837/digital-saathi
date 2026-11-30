import 'package:flutter/material.dart';

import '../controllers/saathi_controller.dart';
import '../strings_hi.dart';
import '../theme/saathi_theme.dart';
import '../widgets/guide_highlight.dart';
import '../widgets/saathi_button.dart';

class DemoMessagesScreen extends StatefulWidget {
  const DemoMessagesScreen({super.key, required this.c});
  final SaathiController c;

  @override
  State<DemoMessagesScreen> createState() => _DemoMessagesScreenState();
}

class _DemoMessagesScreenState extends State<DemoMessagesScreen> {
  late final TextEditingController _draft = TextEditingController(text: widget.c.confirmMessage);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.c.confirmContact;
    final sent = widget.c.demoSentMessage;
    return _DemoAppFrame(
      title: StringsHi.demo.messagesTitle,
      onBack: widget.c.returnFromDemo,
      guideTarget: widget.c.guideTarget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DemoBadge(),
          const SizedBox(height: 12),
          Row(
            children: [
              const CircleAvatar(backgroundColor: Color(0xffc9e7de), child: Icon(Icons.person, color: Color(0xff315a50))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(contact?.name ?? 'Contact', style: st(20, weight: FontWeight.w700, color: SaathiColors.inkDeep)),
                  Text(contact?.relation ?? 'Messages', style: st(13, color: SaathiColors.inkDeep.op(0.65))),
                ]),
              ),
            ],
          ),
          const Divider(height: 24),
          Container(
            constraints: const BoxConstraints(minHeight: 210),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xfff1f4f2), borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Aaj', textAlign: TextAlign.center, style: st(12, color: SaathiColors.inkDeep.op(0.55))),
                const SizedBox(height: 32),
                if (sent != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(maxWidth: 250),
                      decoration: BoxDecoration(color: const Color(0xffd6f5d7), borderRadius: BorderRadius.circular(16)),
                      child: Text(sent, style: st(17, color: SaathiColors.inkDeep, height: 1.35)),
                    ),
                  )
                else
                  Text('Sandesh yahan dikhai dega.', textAlign: TextAlign.center,
                      style: st(15, color: SaathiColors.inkDeep.op(0.6))),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _draft,
            minLines: 2,
            maxLines: 4,
            style: st(17, color: SaathiColors.inkDeep),
            decoration: InputDecoration(
              hintText: StringsHi.demo.draftHint,
              filled: true,
              fillColor: SaathiColors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 12),
          if (sent == null)
            ElevatedButton.icon(
              onPressed: _draft.text.trim().isEmpty ? null : () => widget.c.demoMessageSent(_draft.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff20a464),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(56),
                textStyle: st(18, weight: FontWeight.w700),
              ),
              icon: const Icon(Icons.send_rounded),
              // Text = accessible name "Bhejein": the guide finds the button by it.
              label: Text(StringsHi.demo.sendButton),
            )
          else ...[
            Text(StringsHi.demo.sentLabel, textAlign: TextAlign.center,
                style: st(15, color: SaathiColors.inkDeep, weight: FontWeight.w600)),
            const SizedBox(height: 10),
            SaathiButton(label: StringsHi.demo.backToSaathi, icon: Icons.arrow_back_rounded,
                onPressed: widget.c.returnFromDemo),
          ],
        ],
      ),
    );
  }
}

class DemoDialerScreen extends StatelessWidget {
  const DemoDialerScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final contact = c.confirmContact;
    final calling = c.demoCallStarted && !c.demoCallEnded;
    final ended = c.demoCallEnded;
    return _DemoAppFrame(
      title: StringsHi.demo.dialerTitle,
      onBack: c.returnFromDemo,
      guideTarget: c.guideTarget,
      child: Column(
        children: [
          const _DemoBadge(),
          const SizedBox(height: 28),
          CircleAvatar(
            radius: 38,
            backgroundColor: const Color(0xffd9e8f7),
            child: Icon(calling ? Icons.call_rounded : (ended ? Icons.call_end_rounded : Icons.person_rounded),
                size: 40, color: const Color(0xff24558a)),
          ),
          const SizedBox(height: 14),
          Text(contact?.name ?? 'Contact', style: st(24, color: SaathiColors.inkDeep, weight: FontWeight.w700)),
          Text(contact?.phoneE164 ?? '', style: st(17, color: SaathiColors.inkDeep.op(0.65))),
          const SizedBox(height: 24),
          if (calling)
            Text(StringsHi.demo.calling(contact?.name ?? 'Contact'),
                textAlign: TextAlign.center, style: st(19, color: SaathiColors.inkDeep, weight: FontWeight.w600))
          else if (ended)
            Text(StringsHi.demo.callEnded,
                textAlign: TextAlign.center, style: st(19, color: SaathiColors.inkDeep, weight: FontWeight.w600))
          else
            _DialPad(),
          const SizedBox(height: 24),
          // Tooltips = accessible names "Call" / "Call kaatein": the guide finds the buttons by them.
          if (ended)
            SaathiButton(label: StringsHi.demo.backToSaathi, icon: Icons.arrow_back_rounded,
                onPressed: c.returnFromDemo)
          else if (calling)
            FloatingActionButton.large(
              heroTag: 'demo-end-call',
              tooltip: StringsHi.demo.endCallButton,
              onPressed: c.demoCallEnd,
              backgroundColor: const Color(0xffd93025),
              foregroundColor: Colors.white,
              child: const Icon(Icons.call_end_rounded, size: 32),
            )
          else
            FloatingActionButton.large(
              heroTag: 'demo-call',
              tooltip: StringsHi.demo.callButton,
              onPressed: contact == null ? null : c.demoCallPressed,
              backgroundColor: const Color(0xff20a464),
              foregroundColor: Colors.white,
              child: const Icon(Icons.call_rounded, size: 32),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _DemoAppFrame extends StatelessWidget {
  const _DemoAppFrame({required this.title, required this.onBack, required this.child, this.guideTarget});
  final String title;
  final VoidCallback onBack;
  final Widget child;
  /// Accessible name of the button the guide rings (null = no guide).
  final String? guideTarget;

  @override
  Widget build(BuildContext context) => GuideHighlight(
      targetLabel: guideTarget,
      child: Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        decoration: BoxDecoration(color: const Color(0xfffafbf9), borderRadius: BorderRadius.circular(28)),
        child: Column(
          children: [
            Row(children: [
              IconButton(onPressed: onBack, icon: const Icon(Icons.arrow_back_rounded, color: Color(0xff203c39))),
              Expanded(child: Text(title, style: st(19, color: const Color(0xff203c39), weight: FontWeight.w700))),
              const Icon(Icons.more_vert_rounded, color: Color(0xff203c39)),
            ]),
            Expanded(child: SingleChildScrollView(child: child)),
          ],
        ),
      ));
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xfff6dfb5), borderRadius: BorderRadius.circular(99)),
          child: Text(StringsHi.demo.demoLabel, style: st(12, color: const Color(0xff5a421f), weight: FontWeight.w700)),
        ),
      );
}

class _DialPad extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.75,
      children: digits
          .map((digit) => Center(child: Text(digit, style: const TextStyle(fontSize: 22, color: Color(0xff263b38)))))
          .toList(),
    );
  }
}
