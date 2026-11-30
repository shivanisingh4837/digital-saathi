import 'package:digital_saathi/controllers/saathi_controller.dart';
import 'package:flutter_test/flutter_test.dart';

LessonCommand? p(String s) => SaathiController.parseLessonCommand(s);

void main() {
  test('next: aage / agla / fir / ho gaya / haan / theek hai', () {
    for (final s in ['aage', 'Aage chalo', 'agla', 'fir', 'phir', 'ho gaya', 'haan', 'theek hai', 'next']) {
      expect(p(s), LessonCommand.next, reason: s);
    }
  });

  test('repeat: phir se / fir se / dobara / samjha nahi (not "no", not "next")', () {
    for (final s in ['phir se', 'fir se batao', 'dobara', 'samjha nahi', 'ek baar phir se boliye']) {
      expect(p(s), LessonCommand.repeat, reason: s);
    }
  });

  test('back, video, stop, no', () {
    expect(p('peeche jao'), LessonCommand.back);
    expect(p('pichla step'), LessonCommand.back);
    expect(p('video dikhao'), LessonCommand.video);
    expect(p('bas'), LessonCommand.stop);
    expect(p('band karo'), LessonCommand.stop);
    expect(p('rehne do'), LessonCommand.stop);
    expect(p('nahi'), LessonCommand.no);
  });

  test('Devanagari from hi-IN speech recognition', () {
    expect(p('आगे'), LessonCommand.next);
    expect(p('फिर से'), LessonCommand.repeat);
    expect(p('बस'), LessonCommand.stop);
  });

  test('silence or chatter -> nothing', () {
    expect(p(''), isNull);
    expect(p('   '), isNull);
    expect(p('mausam kaisa hai'), isNull);
  });
}
