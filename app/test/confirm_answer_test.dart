// Spoken answers on the confirm screen ("Priya ko yahi sandesh bhejun...?").
//   flutter test test/confirm_answer_test.dart
import 'package:digital_saathi/controllers/saathi_controller.dart';
import 'package:flutter_test/flutter_test.dart';

ConfirmAnswer? parse(String s) => SaathiController.parseConfirmAnswer(s);

void main() {
  test('yes (Roman)', () {
    for (final s in ['haan', 'Haan ji', 'ha', 'ji', 'theek hai', 'ok', 'haan bhej do', 'kar do', 'bilkul', 'yes']) {
      expect(parse(s), ConfirmAnswer.yes, reason: s);
    }
  });

  test('yes (Devanagari, as speech recognition writes it)', () {
    for (final s in ['हाँ', 'हां', 'जी', 'जी हाँ', 'ठीक है', 'हाँ भेज दो', 'कर दो']) {
      expect(parse(s), ConfirmAnswer.yes, reason: s);
    }
  });

  test('no', () {
    for (final s in ['nahi', 'nahin', 'na', 'mat bhejo', 'rehne do', 'cancel', 'नहीं', 'मत करो', 'नही']) {
      expect(parse(s), ConfirmAnswer.no, reason: s);
    }
  });

  test('"no" words win over "yes" words ("mat karo", "haan nahi")', () {
    expect(parse('mat karo'), ConfirmAnswer.no);
    expect(parse('haan nahi'), ConfirmAnswer.no);
  });

  test('edit', () {
    for (final s in ['badlo', 'badal do', 'phir se', 'dobara bolna hai', 'बदलो']) {
      expect(parse(s), ConfirmAnswer.edit, reason: s);
    }
  });

  test('nothing usable -> null (Saathi asks "Haan ya Nahi boliye" once)', () {
    for (final s in ['', '   ', 'kal milte hain', 'मौसम']) {
      expect(parse(s), isNull, reason: s);
    }
  });
}
