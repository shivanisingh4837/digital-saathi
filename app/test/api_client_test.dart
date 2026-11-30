// What the Flutter app SENDS to each backend endpoint and how it READS the replies.
// Offline: a fake network layer answers in the hosted API's exact shape.
//   flutter test test/api_client_test.dart
import 'dart:io';

import 'package:digital_saathi/models/local_contact.dart';
import 'package:digital_saathi/services/api.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';
import 'support/fake_backend.dart';

const base = 'https://saathi.example/api';

HttpSaathiApi client(FakeBackend backend, {String key = 'test-key'}) =>
    HttpSaathiApi(base, apiKey: key, adapter: backend);

Future<IntentResult> say(FakeBackend backend, String text, {LocalContact? contact, String language = 'hinglish'}) =>
    client(backend).understand(text, matchedContact: contact, language: language, platform: 'web');

void main() {
  group('/understand request', () {
    test('sends text, language and the contact WORDS from the sentence, nothing else', () async {
      final backend = FakeBackend({'/understand': understandReply('call')});
      await say(backend, 'beti ko call karo', contact: priya);

      final r = backend.last('/understand');
      expect(r.method, 'POST');
      expect(r.body, {'text': 'beti ko call karo', 'language': 'hinglish', 'contact': 'beti'});
    });

    test('never sends the phone number, id, platform or the old matched_contact object', () async {
      final backend = FakeBackend({'/understand': understandReply('call')});
      await say(backend, 'Priya ko call karo', contact: priya);

      final body = backend.last('/understand').body!;
      expect(body.keys, isNot(contains('platform')));
      expect(body.keys, isNot(contains('matched_contact')));
      expect(body.toString(), isNot(contains('+919876543210')));
      expect(body.toString(), isNot(contains('c-priya')));
      expect(body['contact'], 'Priya');
    });

    test('contact words keep the spelling used in the sentence, longest match first', () async {
      final backend = FakeBackend({'/understand': understandReply('call')});
      await say(backend, 'SHARMA JI ko phone lagao', contact: sharmaJi);
      expect(backend.last('/understand').body!['contact'], 'SHARMA JI');
    });

    test('sends the matcher words as said, even in Devanagari', () async {
      final backend = FakeBackend({'/understand': understandReply('call')});
      await client(backend).understand('प्रिया को फोन लगाओ',
          matchedContact: priya, contactPhrase: 'प्रिया', language: 'hinglish', platform: 'web');
      expect(backend.last('/understand').body!['contact'], 'प्रिया');
    });

    test('a contactPhrase that is not in the text is not sent', () async {
      final backend = FakeBackend({'/understand': understandReply('call')});
      await client(backend).understand('beti ko call karo',
          matchedContact: priya, contactPhrase: 'xyz', language: 'hinglish', platform: 'web');
      expect(backend.last('/understand').body!['contact'], 'beti');   // falls back to the name lookup
    });

    test('no contact field when no contact was matched', () async {
      final backend = FakeBackend({'/understand': understandReply('youtube', {'query': 'bhajan'})});
      await say(backend, 'bhajan lagao');
      expect(backend.last('/understand').body!.containsKey('contact'), isFalse);
    });

    test('sends the X-API-Key header when a key is set', () async {
      final backend = FakeBackend({'/understand': understandReply('unknown')});
      await say(backend, 'hello');
      expect(backend.last('/understand').headers['X-API-Key'], 'test-key');
    });

    test('no X-API-Key header when no key is set', () async {
      final backend = FakeBackend({'/understand': understandReply('unknown')});
      await client(backend, key: '').understand('hello', language: 'hinglish', platform: 'web');
      expect(backend.last('/understand').headers.containsKey('X-API-Key'), isFalse);
    });

    test('empty text is not sent at all', () async {
      final backend = FakeBackend({});
      expect(await say(backend, '   '), isA<NotUnderstood>());
      expect(backend.sent, isEmpty);
    });

    test('text longer than 500 characters is cut to 500', () async {
      final backend = FakeBackend({'/understand': understandReply('unknown')});
      await say(backend, 'a' * 800);
      expect((backend.last('/understand').body!['text'] as String).length, 500);
    });
  });

  group('/understand replies', () {
    test('message -> confirm with the LOCAL contact (phone number from the device)', () async {
      final backend = FakeBackend({
        '/understand': understandReply('message', {'contact_name': 'Priya', 'contact_source': 'app', 'message': 'main aa raha hoon'}),
      });
      final r = await say(backend, 'Priya ko bolo ki main aa raha hoon', contact: priya);
      expect(r, isA<SendMessageConfirm>());
      r as SendMessageConfirm;
      expect(r.contact.phoneE164, '+919876543210');
      expect(r.message, 'main aa raha hoon');
    });

    test('named someone who is not saved -> ContactNotSaved with the name', () async {
      final backend = FakeBackend({
        '/understand': understandReply('message', {'contact_name': 'mohan lal', 'contact_source': 'text', 'message': 'hi'}),
      });
      final r = await say(backend, 'Mohan Lal ko bolo ki hi');
      expect(r, isA<ContactNotSaved>().having((c) => c.name, 'name', 'Mohan Lal'));
    });

    test('call to someone not saved -> ContactNotSaved', () async {
      final backend = FakeBackend({'/understand': understandReply('call', {'contact_name': 'mohan', 'contact_source': 'text'})});
      expect(await say(backend, 'Mohan ko call karo'), isA<ContactNotSaved>());
    });

    test('no name at all -> ask who', () async {
      final backend = FakeBackend({'/understand': understandReply('message', {'needs': 'contact'})});
      final r = await say(backend, 'message bhejo ki main aa raha hoon');
      expect(r, isA<AskAgain>().having((a) => a.needs, 'needs', 'contact'));
    });

    test('message with needs=message -> ask what to send', () async {
      final backend = FakeBackend({'/understand': understandReply('message', {'needs': 'message'})});
      final r = await say(backend, 'Priya ko message karo', contact: priya);
      expect(r, isA<AskAgain>().having((a) => a.needs, 'needs', 'message'));
    });

    test('follow-up questions say which action they belong to', () async {
      var backend = FakeBackend({'/understand': understandReply('message', {'needs': 'message'})});
      expect(await say(backend, 'Meena ko sandesh bhejo', contact: priya),
          isA<AskAgain>().having((a) => a.intent, 'intent', 'message'));
      backend = FakeBackend({'/understand': understandReply('youtube', {'needs': 'query'})});
      expect(await say(backend, 'youtube chalao'), isA<AskAgain>().having((a) => a.intent, 'intent', 'youtube'));
      backend = FakeBackend({'/understand': understandReply('call', {'needs': 'contact'})});
      expect(await say(backend, 'call karo'), isA<AskAgain>().having((a) => a.intent, 'intent', 'call'));
    });

    test('linkFor builds the same links for follow-up answers', () {
      expect(HttpSaathiApi.linkFor('youtube', 'bhajan', null).queryParameters['search_query'], 'bhajan');
      expect(HttpSaathiApi.linkFor('maps', 'mandir', null).path, '/maps/search/');
    });

    test('call -> confirm call', () async {
      final backend = FakeBackend({'/understand': understandReply('call', {'contact_name': 'Rahul', 'contact_source': 'app'})});
      final r = await say(backend, 'Rahul ko call karo', contact: rahul);
      expect(r, isA<CallConfirm>().having((c) => c.contact.id, 'contact', 'c-rahul'));
    });

    test('youtube -> confirm, then a YouTube search link', () async {
      final backend = FakeBackend({'/understand': understandReply('youtube', {'query': 'Kishore Kumar ke purane gaane'})});
      final r = await say(backend, 'Kishore Kumar ke purane gaane sunao');
      expect(r, isA<OpenLinkConfirm>());
      r as OpenLinkConfirm;
      expect(r.kind, 'youtube');
      expect(r.url.host, 'www.youtube.com');
      expect(r.url.queryParameters['search_query'], 'Kishore Kumar ke purane gaane');
    });

    test('search -> Google link', () async {
      final backend = FakeBackend({'/understand': understandReply('search', {'query': 'aaj ka mausam'})});
      final r = await say(backend, 'aaj ka mausam btao') as OpenLinkConfirm;
      expect(r.url.toString(), 'https://www.google.com/search?q=aaj+ka+mausam');
    });

    test('maps directions -> Google Maps directions link', () async {
      final backend = FakeBackend({'/understand': understandReply('maps', {'query': 'mandir', 'maps_mode': 'directions'})});
      final r = await say(backend, 'mandir kaise jaun') as OpenLinkConfirm;
      expect(r.url.path, '/maps/dir/');
      expect(r.url.queryParameters, {'api': '1', 'destination': 'mandir'});
    });

    test('maps place search -> Google Maps search link', () async {
      final backend = FakeBackend({'/understand': understandReply('maps', {'query': 'hospital', 'maps_mode': 'search'})});
      final r = await say(backend, 'paas mein hospital') as OpenLinkConfirm;
      expect(r.url.path, '/maps/search/');
      expect(r.url.queryParameters['query'], 'hospital');
    });

    test('youtube without a query -> ask what to play', () async {
      final backend = FakeBackend({'/understand': understandReply('youtube', {'needs': 'query'})});
      final r = await say(backend, 'youtube chalao');
      expect(r, isA<AskAgain>().having((a) => a.needs, 'needs', 'query'));
    });

    test('money_blocked -> block screen with alert', () async {
      final backend = FakeBackend({
        '/understand': understandReply('money_blocked', {'money_kind': 'otp_share', 'suggest_alert': true, 'reason': 'otp_share'}),
      });
      final r = await say(backend, 'bank wale ko OTP bata do');
      expect(r, isA<MoneyBlocked>()
          .having((m) => m.suggestAlert, 'alert', true)
          .having((m) => m.reason, 'reason', 'otp_share'));
    });

    test('unknown and not-yet-supported intents -> not understood', () async {
      for (final intent in ['unknown', 'send_photo', 'send_voice', 'video_call', 'read_aloud', 'scam_check', 'add_contact']) {
        final backend = FakeBackend({'/understand': understandReply(intent)});
        expect(await say(backend, 'x', contact: priya), isA<NotUnderstood>(), reason: intent);
      }
    });
  });

  group('how_to / phone_setting -> /ask', () {
    test('how_to calls /ask with the same question and the language mapped', () async {
      final backend = FakeBackend({
        '/understand': understandReply('how_to'),
        '/ask': askReply('saathi_lesson', {
          'task': 'send_photo',
          'title': 'Photo bhejna',
          'steps': [
            {'n': 1, 'text': 'Saathi se boliye: Priya ko photo bhejo.'},
            {'n': 2, 'text': 'Haan boliye.'},
          ],
          'video': {'kind': 'video', 'url': 'https://www.youtube.com/watch?v=abc', 'video_id': 'abc', 'title': 't', 'channel': '@WhatsApp'},
          'source': 'fixed',
        }),
      });
      final r = await say(backend, 'WhatsApp pe photo kaise bhejte hain', language: 'hindi');

      expect(backend.paths, ['/understand', '/ask']);
      expect(backend.last('/ask').body, {'question': 'WhatsApp pe photo kaise bhejte hain', 'output_text_lang': 'hi'});
      expect(r, isA<ApiLesson>());
      r as ApiLesson;
      expect(r.task, 'send_photo');
      expect(r.title, 'Photo bhejna');
      expect(r.steps, ['Saathi se boliye: Priya ko photo bhejo.', 'Haan boliye.']);
      expect(r.videoUrl, 'https://www.youtube.com/watch?v=abc');
    });

    test('hinglish profile asks /ask for hinglish', () async {
      final backend = FakeBackend({'/understand': understandReply('how_to'), '/ask': askReply('unknown')});
      await say(backend, 'kaise');
      expect(backend.last('/ask').body!['output_text_lang'], 'hinglish');
    });

    test('phone_setting -> lesson with the settings screen to open', () async {
      final backend = FakeBackend({
        '/understand': understandReply('phone_setting', {'setting': 'wifi', 'action': 'on', 'open_settings': 'android.settings.panel.action.WIFI'}),
        '/ask': askReply('phone_setting', {
          'task': 'wifi',
          'action': 'on',
          'title': 'Wi-Fi chalu karna',
          'steps': [{'n': 1, 'text': 'Upar se neeche kheenchiye.'}],
          'open_settings': 'android.settings.panel.action.WIFI',
          'source': 'ai',
        }),
      });
      final r = await say(backend, 'wifi chalu kro') as ApiLesson;
      expect(r.kind, 'phone_setting');
      expect(r.openSettings, 'android.settings.panel.action.WIFI');
      expect(r.steps, ['Upar se neeche kheenchiye.']);
    });

    test('phone setting with no steps (AI off) is still a lesson, not an error', () async {
      final backend = FakeBackend({
        '/understand': understandReply('phone_setting', {'setting': 'wifi', 'action': 'on'}),
        '/ask': askReply('phone_setting', {'task': 'wifi', 'title': 'Wi-Fi chalu karna', 'open_settings': 'android.settings.panel.action.WIFI'}),
      });
      final r = await say(backend, 'wifi chalu kro');
      expect(r, isA<ApiLesson>().having((l) => l.steps, 'steps', isEmpty));
    });

    test('app how-to with only a video still becomes a lesson', () async {
      final backend = FakeBackend({
        '/understand': understandReply('how_to'),
        '/ask': askReply('app_howto', {
          'task': 'whatsapp_block',
          'title': 'WhatsApp pe block karna',
          'video': {'kind': 'channel_search', 'url': 'https://www.youtube.com/@WhatsApp/search?query=block', 'video_id': null, 'title': null, 'channel': '@WhatsApp'},
        }),
      });
      final r = await say(backend, 'block kaise karte hain') as ApiLesson;
      expect(r.steps, isEmpty);
      expect(r.videoUrl, contains('@WhatsApp'));
    });

    test('send_message / call lessons use the built-in mock-up lesson', () async {
      for (final task in ['send_message', 'call']) {
        final backend = FakeBackend({
          '/understand': understandReply('how_to'),
          '/ask': askReply('saathi_lesson', {'task': task, 'title': 'x', 'steps': [{'n': 1, 'text': 'y'}]}),
        });
        expect(await say(backend, 'sikhao'), isA<TeachLesson>().having((t) => t.lesson, 'lesson', task));
      }
    });

    test('/ask says money -> blocked', () async {
      final backend = FakeBackend({'/understand': understandReply('how_to'), '/ask': askReply('money_blocked', {'suggest_alert': true})});
      expect(await say(backend, 'UPI kaise chalate hain'), isA<MoneyBlocked>());
    });

    test('/ask unknown -> not understood', () async {
      final backend = FakeBackend({'/understand': understandReply('how_to'), '/ask': askReply('unknown')});
      expect(await say(backend, 'chand kaise jaate hain'), isA<NotUnderstood>());
    });

    test('/ask fails -> built-in lesson instead of an error', () async {
      final backend = FakeBackend({'/understand': understandReply('how_to'), '/ask': const FakeReply(500, {'error': 'server_error'})});
      expect(await say(backend, 'kaise'), isA<TeachLesson>());
    });

    test('ask() can also be called directly', () async {
      final backend = FakeBackend({
        '/ask': askReply('app_howto', {'task': 'whatsapp_group', 'title': 'Group', 'video': {'kind': 'video', 'url': 'https://youtu.be/x', 'channel': '@WhatsApp'}}),
      });
      expect(await client(backend).ask('group kaise banate hain', language: 'hinglish'), isA<ApiLesson>());
      expect(backend.paths, ['/ask']);
    });
  });

  group('errors and retries', () {
    test('401 (wrong key) -> server error, not retried', () async {
      final backend = FakeBackend({
        '/understand': const FakeReply(401, {'error': 'unauthorized', 'detail': 'missing or invalid API key', 'field': null}),
      });
      expect(await say(backend, 'hi'), isA<ServerError>());
      expect(backend.sent, hasLength(1));
    });

    test('400 / 422 / 429 / 500 -> server error, not retried', () async {
      for (final status in [400, 422, 429, 500]) {
        final backend = FakeBackend({'/understand': FakeReply(status, const {'error': 'x'})});
        expect(await say(backend, 'hi'), isA<ServerError>(), reason: '$status');
        expect(backend.sent, hasLength(1), reason: '$status');
      }
    });

    test('no internet -> retried once, then server error', () async {
      final backend = FakeBackend({'/understand': const SocketException('no network')});
      expect(await say(backend, 'hi'), isA<ServerError>());
      expect(backend.sent, hasLength(2));
    });

    test('unexpected reply shape -> not understood, no crash', () async {
      final backend = FakeBackend({'/understand': {'something': 'else'}});
      expect(await say(backend, 'hi'), isA<NotUnderstood>());
    });
  });

  group('/health, /scam-check, /contact/parse', () {
    test('health uses GET and returns the server status', () async {
      final backend = FakeBackend({
        '/health': {'status': 'ok', 'version': '0.1.0', 'intent_mode': 'embeddings', 'model': 'ready', 'llm': 'off', 'youtube': 'off'},
      });
      final h = await client(backend).health();
      expect(backend.last('/health').method, 'GET');
      expect(h!['intent_mode'], 'embeddings');
    });

    test('health returns null when the server is unreachable', () async {
      final backend = FakeBackend({'/health': const SocketException('down')});
      expect(await client(backend).health(), isNull);
    });

    test('checkText sends text + output_text_lang and reads allowed + reason', () async {
      final backend = FakeBackend({
        '/scam-check': {'text': 'abe oye kamine', 'allowed': false, 'reason_text': 'Yeh text add nahi ho saka kyunki isme gaali-galoch hai.'},
      });
      final r = await client(backend).checkText('abe oye kamine', outputLang: 'hinglish');
      expect(backend.last('/scam-check').body, {'text': 'abe oye kamine', 'output_text_lang': 'hinglish'});
      expect(r!.allowed, isFalse);
      expect(r.text, 'abe oye kamine');
      expect(r.reasonText, contains('gaali'));
    });

    test('checkText allowed -> no reason', () async {
      final backend = FakeBackend({'/scam-check': {'text': 'Papa main aaungi', 'allowed': true, 'reason_text': null}});
      final r = await client(backend).checkText('Papa main aaungi');
      expect(r!.allowed, isTrue);
      expect(r.reasonText, isNull);
    });

    test('parseContact reads every field', () async {
      final backend = FakeBackend({
        '/contact/parse': {
          'valid': true, 'name': 'Moniya', 'phone_e164': '+15677886777', 'country': 'US',
          'readback': '567, 788, 6777', 'needs': null, 'country_guessed': true,
        },
      });
      final r = await client(backend).parseContact('moniya ka number add krdo 5677886777');
      expect(backend.last('/contact/parse').body, {'text': 'moniya ka number add krdo 5677886777'});
      expect(r!.valid, isTrue);
      expect(r.name, 'Moniya');
      expect(r.phoneE164, '+15677886777');
      expect(r.country, 'US');
      expect(r.countryGuessed, isTrue);
      expect(r.readback, '567, 788, 6777');
    });

    test('parseContact sends country_hint only when given', () async {
      final backend = FakeBackend({'/contact/parse': {'valid': true, 'country_guessed': false}});
      await client(backend).parseContact('Sunil ka number 2025550143', countryHint: 'America');
      expect(backend.last('/contact/parse').body!['country_hint'], 'America');
      await client(backend).parseContact('Sunil ka number 2025550143', countryHint: ' ');
      expect(backend.last('/contact/parse').body!.containsKey('country_hint'), isFalse);
    });

    test('failed scam-check / contact parse -> null', () async {
      final backend = FakeBackend({
        '/scam-check': const FakeReply(401, {'error': 'unauthorized'}),
        '/contact/parse': const FakeReply(500, {'error': 'x'}),
      });
      expect(await client(backend).checkText('x'), isNull);
      expect(await client(backend).parseContact('x'), isNull);
    });
  });
}
