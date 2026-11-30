import 'package:flutter_test/flutter_test.dart';
import 'package:digital_saathi/models/contact.dart';
import 'package:digital_saathi/services/contact_matcher.dart';

void main() {
  const priya = Contact(id: 1, name: 'Priya', relation: 'beti', aliases: ['guddu'], phoneE164: '+919876543210');
  const rahul = Contact(id: 2, name: 'Rahul', relation: 'beta', phoneE164: '+919123456780', isMoneyGuardian: true);
  const sharma = Contact(id: 3, name: 'Sharma ji', phoneE164: '+919988776655');
  const amit = Contact(id: 4, name: 'Amit', relation: 'beta', phoneE164: '+919000000001');
  const priyanka = Contact(id: 5, name: 'Priyanka', phoneE164: '+919000000002');
  final contacts = [priya, rahul, sharma];
  const matcher = ContactMatcher();

  test('finds a name and returns the words as they appear', () {
    final r = matcher.match('Priya ko bolo ki main kal aaunga', contacts);
    expect(r.single?.contact.id, 1);
    expect(r.contactForApi, 'Priya');
    expect(r.single?.startWord, 0);
  });

  test('two-word name beats nothing', () {
    final r = matcher.match('Sharma ji ko call karo', contacts);
    expect(r.single?.contact.id, 3);
    expect(r.contactForApi, 'Sharma ji');
  });

  test('relation word', () {
    final r = matcher.match('beti ko video call karo', contacts);
    expect(r.single?.contact.id, 1);
    expect(r.single?.kind, MatchKind.relation);
    expect(r.contactForApi, 'beti');
  });

  test('alias', () {
    expect(matcher.match('guddu ko phone lagao', contacts).single?.contact.id, 1);
  });

  test('small spelling difference (fuzzy)', () {
    final r = matcher.match('Pria ko message bhejo', contacts);
    expect(r.single?.contact.id, 1);
    expect(r.single!.score, lessThan(1.0));
    expect(r.contactForApi, 'Pria');
  });

  test('name at the end of the sentence', () {
    final r = matcher.match('main kal aaunga, Rahul ko bata do', contacts);
    expect(r.single?.contact.id, 2);
    expect(r.contactForApi, 'Rahul');
  });

  test('exact name wins over a fuzzy one', () {
    final r = matcher.match('Priyanka ko call karo', [priya, priyanka]);
    expect(r.single?.contact.id, 5);
  });

  test('two contacts with the same relation is ambiguous', () {
    final r = matcher.match('beta ko call karo', [rahul, amit]);
    expect(r.isAmbiguous, isTrue);
    expect(r.best.map((m) => m.contact.id).toSet(), {2, 4});
    expect(r.contactForApi, 'beta');
  });

  test('no contact in the text', () {
    final r = matcher.match('bhajan lagao', contacts);
    expect(r.found, isFalse);
    expect(r.contactForApi, isNull);
  });

  test('command words are never contacts', () {
    const odd = Contact(id: 9, name: 'Call', phoneE164: '+919000000009');
    expect(matcher.match('Rahul ko call karo', [odd]).found, isFalse);
  });

  test('punctuation and case are ignored', () {
    expect(matcher.match('PRIYA, ko bolo!', contacts).contactForApi, 'PRIYA');
  });
}
