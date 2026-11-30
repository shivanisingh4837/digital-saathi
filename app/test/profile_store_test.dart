// Local storage of the elder's profile and family contacts (ProfileStore -> SharedPreferencesAsync).
// Runs offline: the platform store is replaced by an in-memory one.
//   flutter test test/profile_store_test.dart
import 'package:digital_saathi/models/local_contact.dart';
import 'package:digital_saathi/services/profile_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support/demo_data.dart';

void main() {
  setUp(() {
    // Fresh, empty store for every test.
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  test('nothing saved yet -> load returns null (app shows profile setup)', () async {
    expect(await ProfileStore().load(), isNull);
  });

  test('saves and loads the profile with every contact field', () async {
    final store = ProfileStore();
    await store.save(demoProfile);

    final loaded = await store.load();
    expect(loaded, isNotNull);
    expect(loaded!.name, 'Kamla Devi');
    expect(loaded.age, 68);
    expect(loaded.language, 'hinglish');
    expect(loaded.contacts.map((c) => c.name), ['Priya', 'Rahul', 'Sharma ji']);

    final p = loaded.contacts.first;
    expect(p.id, 'c-priya');
    expect(p.relation, 'beti');
    expect(p.phoneE164, '+919876543210');
    expect(p.aliases, ['bitiya']);
    expect(p.role, 'family');
    expect(loaded.contacts[1].role, 'authoritative');   // money decision person survives
  });

  test('a new ProfileStore instance reads what another one saved (app restart)', () async {
    await ProfileStore().save(demoProfile);
    final afterRestart = await ProfileStore().load();
    expect(afterRestart!.contacts, hasLength(3));
  });

  test('saving again replaces the old profile', () async {
    final store = ProfileStore();
    await store.save(demoProfile);
    await store.save(const SaathiProfile(name: 'Ramesh', age: 72, language: 'hindi', contacts: [priya]));

    final loaded = await store.load();
    expect(loaded!.name, 'Ramesh');
    expect(loaded.language, 'hindi');
    expect(loaded.contacts.single.name, 'Priya');
  });

  test('Hindi (Devanagari) names are stored unchanged', () async {
    const contact = LocalContact(id: 'c-1', name: 'प्रिया', relation: 'बेटी', phoneE164: '+919876543210');
    final store = ProfileStore();
    await store.save(const SaathiProfile(name: 'कमला देवी', age: 70, language: 'hindi', contacts: [contact]));

    final loaded = await store.load();
    expect(loaded!.name, 'कमला देवी');
    expect(loaded.contacts.single.name, 'प्रिया');
    expect(loaded.contacts.single.relation, 'बेटी');
  });

  test('profile with no contacts is allowed', () async {
    final store = ProfileStore();
    await store.save(const SaathiProfile(name: 'Kamla', age: 68, language: 'hinglish', contacts: []));
    expect((await store.load())!.contacts, isEmpty);
  });

  test('clear() forgets the profile', () async {
    final store = ProfileStore();
    await store.save(demoProfile);
    await store.clear();
    expect(await store.load(), isNull);
  });

  test('corrupted stored data is removed instead of crashing the app', () async {
    await SharedPreferencesAsync().setString('digital_saathi.round2.profile', '{not json');
    final store = ProfileStore();
    expect(await store.load(), isNull);
    expect(await SharedPreferencesAsync().getString('digital_saathi.round2.profile'), isNull);
  });

  test('old data missing optional fields still loads with defaults', () async {
    await SharedPreferencesAsync().setString(
      'digital_saathi.round2.profile',
      '{"name":"Kamla","age":68,"contacts":[{"id":"c1","name":"Priya","phone_e164":"+919876543210"}]}',
    );
    final loaded = await ProfileStore().load();
    expect(loaded!.language, 'hinglish');
    expect(loaded.contacts.single.relation, '');
    expect(loaded.contacts.single.aliases, isEmpty);
    expect(loaded.contacts.single.role, 'family');
  });

  test('the API context never includes the phone number', () {
    expect(priya.toApiContext().containsKey('phone_e164'), isFalse);
    expect(priya.toApiContext().values, isNot(contains('+919876543210')));
  });
}
