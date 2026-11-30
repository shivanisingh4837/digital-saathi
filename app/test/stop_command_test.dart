import 'package:digital_saathi/controllers/saathi_controller.dart';
import 'package:flutter_test/flutter_test.dart';

bool stop(String s) => SaathiController.isStopCommand(s);

void main() {
  test('stop words on their own, or with polite / filler words', () {
    for (final s in ['ruko', 'Ruko', 'ruk jao', 'abhi ruko', 'bas', 'bas karo', 'band karo', 'rehne do',
        'wapas jao', 'peeche jao', 'cancel', 'Saathi ruko', 'ek minute ruko', 'रुको', 'बस']) {
      expect(stop(s), isTrue, reason: s);
    }
  });

  test('a real answer that only contains a stop word is NOT a stop', () {
    for (final s in ['bas pahunch raha hoon', 'Meena ko bolo ruko main aa raha hoon', 'TV band ho gaya kya',
        'Rahul', 'haan', '']) {
      expect(stop(s), isFalse, reason: s);
    }
  });

  test('ruko on the home screen while waiting = no', () {
    expect(SaathiController.parseReadyAnswer('ruko'), ReadyAnswer.no);
  });
}
