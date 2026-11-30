import 'package:digital_saathi/controllers/saathi_controller.dart';
import 'package:flutter_test/flutter_test.dart';

ReadyAnswer p(String s) => SaathiController.parseReadyAnswer(s);

void main() {
  test('short yes / wake word -> listening screen', () {
    for (final s in ['haan', 'haan ji', 'Saathi', 'theek hai', 'haan main taiyar hoon', 'main ready hoon']) {
      expect(p(s), ReadyAnswer.yes, reason: s);
    }
  });

  test('short no -> stop and wait for the mic button', () {
    for (final s in ['nahi', 'abhi nahi', 'baad mein', 'abhi nahi baad mein']) {
      expect(p(s), ReadyAnswer.no, reason: s);
    }
  });

  test('a whole command is handled directly (even with haan or na in it)', () {
    for (final s in ['Meena ko call karo', 'haan Meena ko call karo', 'Ramesh ko phone karo na', 'message karna seekho']) {
      expect(p(s), ReadyAnswer.command, reason: s);
    }
  });

  test('silence or one stray word -> keep listening quietly', () {
    expect(p(''), ReadyAnswer.unclear);
    expect(p('hmm'), ReadyAnswer.unclear);
  });

  test('Devanagari', () {
    expect(p('हाँ'), ReadyAnswer.yes);
    expect(p('नहीं'), ReadyAnswer.no);
  });
}
