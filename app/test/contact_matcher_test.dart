// Finding saved contacts in what the elder said. Chrome/Android hi-IN speech recognition
// returns DEVANAGARI, while contacts are usually saved in Roman letters.
//   flutter test test/contact_matcher_test.dart
import 'package:digital_saathi/models/local_contact.dart';
import 'package:digital_saathi/services/contact_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

void main() {
  final m = ContactMatcher();
  final contacts = demoProfile.contacts; // Priya (beti), Rahul (beta), Sharma ji (padosi)

  LocalContact? one(String said) => m.match(said, contacts).unique;

  group('Roman text (typed)', () {
    test('name', () => expect(one('Priya ko bolo ki main aa raha hoon'), priya));
    test('relation', () => expect(one('beti ko call karo'), priya));
    test('two-word name', () => expect(one('Sharma ji ko phone lagao'), sharmaJi));
    test('alias', () => expect(one('bitiya ko message karo'), priya));
    test('case does not matter', () => expect(one('PRIYA KO CALL KARO'), priya));
    test('no contact', () => expect(m.match('bhajan lagao', contacts).contacts, isEmpty));
  });

  group('Devanagari (what speech recognition returns)', () {
    test('प्रिया -> Priya', () => expect(one('प्रिया को बोलो कि मैं आ रहा हूँ'), priya));
    test('राहुल -> Rahul', () => expect(one('राहुल को फोन लगाओ'), rahul));
    test('बेटी (relation) -> Priya', () => expect(one('बेटी को कॉल करो'), priya));
    test('बेटा (relation) -> Rahul', () => expect(one('बेटा को कॉल करो'), rahul));
    test('शर्मा जी -> Sharma ji', () => expect(one('शर्मा जी को फोन लगाओ'), sharmaJi));
    test('mixed scripts', () => expect(one('Priya को message भेजो'), priya));
  });

  group('safety', () {
    test('"beti" never matches "beta" (short words must be exact)', () {
      expect(m.match('beti ko call karo', contacts).contacts, [priya]);
      expect(m.match('beta ko call karo', contacts).contacts, [rahul]);
    });

    test('a name inside another word does not match', () {
      expect(m.match('priyanka ko call karo', contacts).contacts, isEmpty);
    });

    test('two contacts named -> ambiguous (app asks which one)', () {
      expect(m.match('Priya aur Rahul ko bolo', contacts).ambiguous, isTrue);
    });

    test('longer names allow one letter difference (kamala ~ kamla)', () {
      const kamla = LocalContact(id: 'k', name: 'Kamla', relation: 'didi', phoneE164: '+919000000000');
      expect(m.match('कमला को फोन लगाओ', [kamla]).unique, kamla);
      expect(m.match('Kamala ko call karo', [kamla]).unique, kamla);
    });

    test('contact saved in Devanagari matches Roman speech too', () {
      const c = LocalContact(id: 'd', name: 'दीदी', relation: '', phoneE164: '+919000000001');
      expect(m.match('didi ko call karo', [c]).unique, c);
    });
  });

  group('words sent to the backend as `contact` (as said)', () {
    ContactMatch m2(String said) => m.match(said, contacts);
    test('Devanagari name', () {
      final r = m2('प्रिया को बोलो कि मैं आ रहा हूँ');
      expect(r.phraseFor(priya), 'प्रिया');
    });
    test('relation word', () => expect(m2('beti ko call karo').phraseFor(priya), 'beti'));
    test('two words, longest term wins', () => expect(m2('Sharma ji ko phone lagao').phraseFor(sharmaJi), 'Sharma ji'));
    test('Devanagari two words', () => expect(m2('शर्मा जी को फोन लगाओ').phraseFor(sharmaJi), 'शर्मा जी'));
    test('original spelling kept', () => expect(m2('PRIYA ko call').phraseFor(priya), 'PRIYA'));
  });

  group('toRoman', () {
    test('common words', () {
      expect(ContactMatcher.toRoman('प्रिया को बोलो'), 'priya ko bolo');
      expect(ContactMatcher.toRoman('राहुल'), 'rahul');
      expect(ContactMatcher.toRoman('शर्मा जी'), 'sharma ji');
      expect(ContactMatcher.toRoman('माँ'), 'ma');
    });
    test('Roman text is unchanged', () => expect(ContactMatcher.toRoman('Priya ko'), 'Priya ko'));
  });
}
