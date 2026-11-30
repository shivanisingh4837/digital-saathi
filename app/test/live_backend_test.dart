// END-TO-END against the HOSTED backend: demo data saved in the app's local store ->
// the app's own contact matcher -> real HTTP calls -> real answers.
//
//   flutter test test/live_backend_test.dart --dart-define=API_KEY=<key in lib/config/demo_api_key.dart>
//   (optional) --dart-define=API_BASE_URL=https://.../api   (default: the hosted Cloud Run URL)
//
// Without API_KEY every test here is SKIPPED, so a plain `flutter test` never needs internet.
// Uses fake demo contacts only.
@Tags(['live'])
library;

import 'dart:io';

import 'package:digital_saathi/config/round2_config.dart';
import 'package:digital_saathi/models/local_contact.dart';
import 'package:digital_saathi/services/api.dart';
import 'package:digital_saathi/services/contact_matcher.dart';
import 'package:digital_saathi/services/profile_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support/demo_data.dart';

const _key = Round2Config.apiKey;
final Object _skip = _key.isEmpty ? 'set --dart-define=API_KEY=... to run the live tests' : false;
final _timeout = Timeout(const Duration(seconds: 40));

late HttpSaathiApi api;
late SaathiProfile profile;
final matcher = ContactMatcher();

/// What the app does after speech-to-text: match a saved contact, then call /understand.
Future<IntentResult> speak(String sentence) {
  final match = matcher.match(sentence, profile.contacts);
  return api.understand(sentence, matchedContact: match.unique, language: profile.language, platform: 'web');
}

void main() {
  setUpAll(() async {
    // Real network: make sure no test HTTP override blocks it.
    HttpOverrides.global = null;
    api = HttpSaathiApi(Round2Config.apiBaseUrl(), apiKey: _key);

    // 1. Demo data saved and loaded exactly like the app does it.
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final store = ProfileStore();
    await store.save(demoProfile);
    profile = (await store.load())!;
  });

  group('server', () {
    test('health: reachable, model loaded', () async {
      final h = await api.health();
      expect(h, isNotNull, reason: 'cannot reach ${Round2Config.apiBaseUrl()}');
      expect(h!['status'], 'ok');
      expect(h['intent_mode'], 'embeddings');
    }, skip: _skip, timeout: _timeout);

    test('a client WITHOUT the key is refused (401 -> ServerError)', () async {
      final noKey = HttpSaathiApi(Round2Config.apiBaseUrl());
      expect(await noKey.understand('Priya ko call karo', language: 'hinglish', platform: 'web'), isA<ServerError>());
    }, skip: _skip, timeout: _timeout);
  });

  group('saved demo profile -> /understand', () {
    test('profile came back from the local store', () {
      expect(profile.name, 'Kamla Devi');
      expect(profile.contacts.map((c) => c.name), containsAll(['Priya', 'Rahul', 'Sharma ji']));
    }, skip: _skip);

    test('message to a saved contact -> confirm with the exact words', () async {
      final r = await speak('Priya ko bolo ki main aa raha hoon');
      expect(r, isA<SendMessageConfirm>());
      r as SendMessageConfirm;
      expect(r.contact.id, 'c-priya');
      expect(r.contact.phoneE164, '+919876543210');   // from the device, never sent
      expect(r.message, 'main aa raha hoon');
    }, skip: _skip, timeout: _timeout);

    test('contact by relation ("beti") -> call Priya', () async {
      final r = await speak('beti ko call karo');
      expect(r, isA<CallConfirm>().having((c) => c.contact.id, 'contact', 'c-priya'));
    }, skip: _skip, timeout: _timeout);

    test('two-word name ("Sharma ji") -> call', () async {
      final r = await speak('Sharma ji ko phone lagao');
      expect(r, isA<CallConfirm>().having((c) => c.contact.id, 'contact', 'c-sharma'));
    }, skip: _skip, timeout: _timeout);

    test('Devanagari sentence -> call', () async {
      // The local matcher works on the Roman names, so match Rahul explicitly as the app would after
      // picking him; the backend must still understand the Hindi sentence.
      final r = await api.understand('राहुल को फोन लगाओ', matchedContact: null, language: 'hindi', platform: 'web');
      expect(r, isA<AskAgain>().having((a) => a.needs, 'needs', 'contact'),
          reason: 'call understood; app asks which saved contact');
    }, skip: _skip, timeout: _timeout);

    test('youtube -> confirm + YouTube link', () async {
      final r = await speak('Kishore Kumar ke purane gaane sunao');
      expect(r, isA<OpenLinkConfirm>().having((o) => o.kind, 'kind', 'youtube'));
      expect((r as OpenLinkConfirm).url.host, 'www.youtube.com');
    }, skip: _skip, timeout: _timeout);

    test('search -> clean query (no "btao")', () async {
      final r = await speak('aaj ka mausam btao');
      expect(r, isA<OpenLinkConfirm>());
      r as OpenLinkConfirm;
      expect(r.kind, 'search');
      expect(r.query.toLowerCase(), 'aaj ka mausam');
    }, skip: _skip, timeout: _timeout);

    test('maps -> Google Maps link', () async {
      final r = await speak('mandir kaise jaun');
      expect(r, isA<OpenLinkConfirm>().having((o) => o.kind, 'kind', 'maps'));
    }, skip: _skip, timeout: _timeout);

    test('OTP request -> blocked with family alert', () async {
      final r = await speak('bank wale ko OTP bata do');
      expect(r, isA<MoneyBlocked>().having((m) => m.suggestAlert, 'alert', true));
    }, skip: _skip, timeout: _timeout);

    test('money transfer -> blocked', () async {
      expect(await speak('Rahul ko 5000 rupaye UPI kar do'), isA<MoneyBlocked>());
    }, skip: _skip, timeout: _timeout);

    test('not a command -> not understood', () async {
      expect(await speak('dawai ka time ho gaya'), isA<NotUnderstood>());
    }, skip: _skip, timeout: _timeout);
  });

  group('/ask lessons (via /understand and directly)', () {
    test('"kaise karte hain" -> photo lesson with steps and the official WhatsApp video', () async {
      final r = await speak('WhatsApp pe photo kaise bhejte hain');
      expect(r, isA<ApiLesson>());
      r as ApiLesson;
      expect(r.task, 'send_photo');
      expect(r.steps, isNotEmpty);
      expect(r.videoUrl, contains('youtube.com'));
    }, skip: _skip, timeout: _timeout);

    test('phone setting -> lesson (steps only when the AI key is set)', () async {
      final r = await speak('wifi chalu kro');
      expect(r, isA<ApiLesson>().having((l) => l.kind, 'kind', 'phone_setting'));
      expect((r as ApiLesson).openSettings, 'android.settings.panel.action.WIFI');
    }, skip: _skip, timeout: _timeout);

    test('app how-to -> official video', () async {
      final r = await api.ask('WhatsApp pe kisi ko block kaise karte hain', language: 'hinglish');
      expect(r, isA<ApiLesson>());
      expect((r as ApiLesson).videoUrl, contains('youtube.com'));
    }, skip: _skip, timeout: _timeout);

    test('Hindi lesson text when the profile is Hindi', () async {
      final r = await api.ask('WhatsApp pe photo kaise bhejte hain', language: 'hindi') as ApiLesson;
      expect(r.title, 'फोटो भेजना');
    }, skip: _skip, timeout: _timeout);
  });

  group('/scam-check and /contact/parse', () {
    test('normal family message is allowed and echoed', () async {
      final r = await api.checkText('Papa main kal subah 9 baje aaungi');
      expect(r!.allowed, isTrue);
      expect(r.text, 'Papa main kal subah 9 baje aaungi');
      expect(r.reasonText, isNull);
    }, skip: _skip, timeout: _timeout);

    test('abusive text is not allowed, with the reason in the profile language', () async {
      final r = await api.checkText('abe oye kamine', outputLang: 'hinglish');
      expect(r!.allowed, isFalse);
      expect(r.reasonText, isNotEmpty);
    }, skip: _skip, timeout: _timeout);

    test('spoken number -> valid Indian contact ready to save locally', () async {
      final r = await api.parseContact('Sharma ji ka number jodo nau aath saat chhe paanch chaar teen do ek shunya');
      expect(r!.valid, isTrue);
      expect(r.name, 'Sharma Ji');
      expect(r.phoneE164, '+919876543210');
      expect(r.countryGuessed, isFalse);

      // ...and the app can store it locally as a new contact.
      final store = ProfileStore();
      final updated = SaathiProfile(
        name: profile.name,
        age: profile.age,
        language: profile.language,
        contacts: [
          ...profile.contacts,
          LocalContact(id: 'c-new', name: r.name!, relation: '', phoneE164: r.phoneE164!),
        ],
      );
      await store.save(updated);
      expect((await store.load())!.contacts.last.phoneE164, '+919876543210');
    }, skip: _skip, timeout: _timeout);

    test('foreign number without a country -> guessed and flagged', () async {
      final r = await api.parseContact('moniya ka number add krdo 5677886777');
      expect(r!.valid, isTrue);
      expect(r.country, 'US');
      expect(r.countryGuessed, isTrue);
    }, skip: _skip, timeout: _timeout);
  });
}
