import 'package:flutter/material.dart';

import '../controllers/saathi_controller.dart';
import '../strings_hi.dart';
import '../theme/saathi_theme.dart';

class _DebugOption {
  const _DebugOption(this.label, this.state, {this.step, this.returned});
  final String label;
  final SaathiState state;
  final int? step;
  final bool? returned;
}

const _options = [
  _DebugOption('1. Splash (2s)', SaathiState.splash),
  _DebugOption('2. Home (Idle)', SaathiState.home),
  _DebugOption('3. Listening', SaathiState.listening),
  _DebugOption('4. Thinking', SaathiState.thinking),
  _DebugOption('5. Confirm (Message / Call)', SaathiState.confirm),
  _DebugOption('6. Teach Card (Messages / Phone)', SaathiState.teachCard),
  _DebugOption('7. Lesson Step (2 / 5)', SaathiState.lessonStep, step: 1),
  _DebugOption('8a. Lesson Done', SaathiState.lessonDone, returned: false),
  _DebugOption('8b. Lesson Done (Returned)', SaathiState.lessonDone, returned: true),
  _DebugOption('9. Money Blocked', SaathiState.moneyBlocked),
  _DebugOption('10. Ask Again', SaathiState.askAgain),
  _DebugOption('11. Not Understood', SaathiState.notUnderstood),
  _DebugOption('12. Error (Fallback)', SaathiState.error),
];

/// Hidden screen picker: long-press the logo, or Shift+D on a laptop.
Future<void> showDebugStateSwitcher(BuildContext context, SaathiController c) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.op(0.7),
    builder: (ctx) => Dialog(
      backgroundColor: SaathiColors.debugPanel,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: SaathiColors.white.op(0.2)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 460, maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(StringsHi.debug.title, style: st(22, weight: FontWeight.w700, height: 1.3)),
                        Text(StringsHi.debug.subtitle,
                            style: st(18, color: SaathiColors.white.op(0.75), height: 1.3)),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: SaathiColors.white),
                    label: Text(StringsHi.debug.close, style: st(18, weight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: SaathiColors.white.op(0.1)),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                itemCount: _options.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final o = _options[i];
                  final selected = c.state == o.state &&
                      (o.state != SaathiState.lessonDone || (o.returned ?? false) == c.lessonReturnedFromApp) &&
                      (o.state != SaathiState.lessonStep || (o.step ?? 0) == c.lessonStepIndex);
                  return Material(
                    color: selected ? SaathiColors.white : SaathiColors.white.op(0.06),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        c.setDebugState(o.state, lessonStep: o.step, returned: o.returned);
                        Navigator.of(ctx).pop();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.label,
                                style: st(19,
                                    weight: FontWeight.w600,
                                    color: selected ? SaathiColors.ink : SaathiColors.white),
                              ),
                            ),
                            Icon(Icons.visibility_outlined,
                                size: 20, color: selected ? SaathiColors.ink : SaathiColors.white.op(0.8)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
