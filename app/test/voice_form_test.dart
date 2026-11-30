import 'package:digital_saathi/services/voice_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('name', () {
    test('drops filler words, keeps the name', () {
      expect(VoiceForm.cleanName('mera naam shashank hai'), 'Shashank');
      expect(VoiceForm.cleanName('Shashank'), 'Shashank');
      expect(VoiceForm.cleanName('main Kamla Devi hoon'), 'Kamla Devi');
    });
    test('Devanagari name stays in Devanagari', () {
      expect(VoiceForm.cleanName('मेरा नाम शशांक है'), 'शशांक');
    });
    test('drops the number and the relation from "name + number" answers', () {
      expect(VoiceForm.cleanName('Rahul mera beta 98765 43210'), 'Rahul');
      expect(VoiceForm.cleanName('Meena ka number 9876543210 hai'), 'Meena');
    });
    test('nothing left -> null', () {
      expect(VoiceForm.cleanName('mera naam hai'), isNull);
      expect(VoiceForm.cleanName('98765 43210'), isNull);
    });
  });

  group('age', () {
    test('digits in either script', () {
      expect(VoiceForm.parseAge('meri umar 72 saal hai'), 72);
      expect(VoiceForm.parseAge('७५'), 75);
    });
    test('no number or out of range -> null', () {
      expect(VoiceForm.parseAge('bahut zyada'), isNull);
      expect(VoiceForm.parseAge('250'), isNull);
    });
  });

  group('phone', () {
    test('Indian mobile in the usual spoken shapes', () {
      expect(VoiceForm.parsePhone('98765 43210'), '+919876543210');
      expect(VoiceForm.parsePhone('Rahul 98765-43210'), '+919876543210');
      expect(VoiceForm.parsePhone('+91 98765 43210'), '+919876543210');
      expect(VoiceForm.parsePhone('91 9876543210'), '+919876543210');
      expect(VoiceForm.parsePhone('09876543210'), '+919876543210');
      expect(VoiceForm.parsePhone('९८७६५४३२१०'), '+919876543210');
    });
    test('incomplete number -> null', () {
      expect(VoiceForm.parsePhone('98765'), isNull);
      expect(VoiceForm.parsePhone('Rahul'), isNull);
    });
    test('read back digit by digit', () {
      expect(VoiceForm.speakablePhone('+919876543210'), '9 8 7 6 5, 4 3 2 1 0');
    });
  });

  group('relation and language', () {
    test('relation word found in the answer', () {
      expect(VoiceForm.relationIn('Rahul mera beta hai'), 'Beta');
      expect(VoiceForm.relationIn('meri beti'), 'Beti');
      expect(VoiceForm.relationIn('Rahul 98765 43210'), isNull);
      expect(VoiceForm.cleanRelation('woh mere padosi hain'), 'Padosi');
      expect(VoiceForm.cleanRelation('mausi ji'), 'Mausi');
    });
    test('Hindi vs Hinglish', () {
      expect(VoiceForm.parseLanguage('Hindi'), 'hindi');
      expect(VoiceForm.parseLanguage('हिंदी में'), 'hindi');
      expect(VoiceForm.parseLanguage('Hinglish'), 'hinglish');
      expect(VoiceForm.parseLanguage('kuch bhi'), 'hinglish');
    });
  });
}
