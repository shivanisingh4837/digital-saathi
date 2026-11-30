import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/round2_config.dart';
import '../models/local_contact.dart';
import 'fake_api.dart';

/// What the app should do after the elder spoke. Built from the hosted backend's answer
/// (POST /api/understand, and POST /api/ask for "kaise karte hain?" questions).
sealed class IntentResult {
  const IntentResult();
}

class SendMessageConfirm extends IntentResult {
  const SendMessageConfirm(this.contact, this.message);
  final LocalContact contact;
  final String message;
}

class CallConfirm extends IntentResult {
  const CallConfirm(this.contact);
  final LocalContact contact;
}

/// Built-in lesson with phone mock-ups (send_message / call).
class TeachLesson extends IntentResult {
  const TeachLesson(this.lesson);
  final String lesson;
}

/// Lesson from /api/ask: Saathi steps, phone-setting steps and/or an official video.
class ApiLesson extends IntentResult {
  const ApiLesson({
    required this.kind,
    required this.task,
    required this.title,
    required this.steps,
    this.videoUrl,
    this.openSettings,
  });
  final String kind;            // saathi_lesson | phone_setting | app_howto
  final String? task;           // send_photo, wifi, whatsapp_block, ...
  final String title;
  final List<String> steps;     // may be empty (video only / AI not available)
  final String? videoUrl;
  final String? openSettings;   // Android settings action (APK only)
}

/// YouTube / Google search / Maps: confirm, then open the link on the elder's tap
/// (browsers block tabs that open without a tap).
class OpenLinkConfirm extends IntentResult {
  const OpenLinkConfirm({required this.kind, required this.query, required this.url});
  final String kind;            // youtube | search | maps
  final String query;
  final Uri url;
}

class MoneyBlocked extends IntentResult {
  const MoneyBlocked({this.suggestAlert = false, this.reason});
  final bool suggestAlert;
  final String? reason;
}

/// The elder named someone (e.g. "Mohan") who is not in the saved contacts.
class ContactNotSaved extends IntentResult {
  const ContactNotSaved(this.name);
  final String name;   // as the backend heard it, e.g. "Mohan"
}

class AskAgain extends IntentResult {
  const AskAgain(this.prompt, {this.needs, this.intent});
  final String prompt;
  final String? needs;
  /// What the elder asked for (message | call | youtube | search | maps), so the app can use
  /// the follow-up answer directly instead of re-guessing from a glued-together sentence.
  final String? intent;
}

class NotUnderstood extends IntentResult {
  const NotUnderstood();
}

class ServerError extends IntentResult {
  const ServerError();
}

/// POST /api/scam-check: is this text OK to show / read aloud?
class TextCheck {
  const TextCheck({required this.text, required this.allowed, this.reasonText});
  final String text;
  final bool allowed;
  final String? reasonText;   // why not, in the requested language (null when allowed)
}

/// POST /api/contact/parse: spoken name + number -> validated number.
class ParsedContact {
  const ParsedContact({
    required this.valid,
    this.name,
    this.phoneE164,
    this.country,
    this.readback,
    this.needs,
    this.countryGuessed = false,
  });
  final bool valid;
  final String? name;
  final String? phoneE164;
  final String? country;
  final String? readback;       // "98765, 43210" for reading back
  final String? needs;          // number | country | contact
  final bool countryGuessed;    // true -> read the country back before saving
}

abstract class SaathiApi {
  /// [matchedContact]: the saved contact Flutter found in [text] (ContactMatcher).
  /// [contactPhrase]: the words in [text] that named it, exactly as said ("प्रिया", "beti").
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    String? contactPhrase,
    required String language,
    required String platform,
  });
}

SaathiApi createSaathiApi() {
  const fake = bool.fromEnvironment('FAKE_API');
  if (fake) return FakeSaathiApi();
  return HttpSaathiApi(Round2Config.apiBaseUrl(), apiKey: Round2Config.apiKey);
}

/// Client for the hosted backend. Contract: docs/api.md on the `backend` branch.
class HttpSaathiApi implements SaathiApi {
  /// [adapter]: tests only, replaces the network layer.
  HttpSaathiApi(String baseUrl, {String apiKey = '', HttpClientAdapter? adapter})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: Round2Config.requestTimeout,
          receiveTimeout: Round2Config.requestTimeout,
          sendTimeout: Round2Config.requestTimeout,
          headers: {
            'Content-Type': 'application/json',
            if (apiKey.isNotEmpty) 'X-API-Key': apiKey,
          },
        )) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    if (apiKey.isEmpty) {
      debugPrint('Saathi API: no API_KEY given (--dart-define=API_KEY=...); the hosted server will answer 401.');
    }
  }

  final Dio _dio;

  @override
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    String? contactPhrase,
    required String language,
    required String platform,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const NotUnderstood();
    final capped = trimmed.length > 500 ? trimmed.substring(0, 500) : trimmed;
    // The words that named the contact: from ContactMatcher, else found by name in the text.
    final phrase = matchedContact == null
        ? null
        : (contactPhrase != null && capped.contains(contactPhrase)
            ? contactPhrase
            : _phraseInText(capped, matchedContact));

    if (kDebugMode) {
      debugPrint('Saathi API /understand: sending (chars=${capped.length}, '
          'contact=${matchedContact != null}, contact_words_sent=${phrase != null})');
    }
    final body = await _post('/understand', {
      'text': capped,
      'language': language,
      // The words in the sentence that name the contact (e.g. "Priya", "beti").
      // The phone number never leaves the device.
      if (phrase != null) 'contact': phrase,
    });
    if (body == null) return const ServerError();
    return _mapUnderstand(body, capped, matchedContact, language);
  }

  Future<IntentResult> _mapUnderstand(
    Map<String, dynamic> body,
    String text,
    LocalContact? contact,
    String language,
  ) async {
    final intent = body['intent'];
    final needs = body['needs'] is String ? body['needs'] as String : null;
    // Name the backend heard in the text when Flutter found no saved contact.
    final heardName = body['contact_name'] is String && (body['contact_name'] as String).trim().isNotEmpty
        ? _titleCase(body['contact_name'] as String)
        : null;
    switch (intent) {
      case 'money_blocked':
        return MoneyBlocked(
          suggestAlert: body['suggest_alert'] == true,
          reason: body['reason'] is String ? body['reason'] as String : null,
        );

      case 'message':
        if (contact == null && heardName != null) return ContactNotSaved(heardName);
        if (contact == null || needs == 'contact') {
          return const AskAgain('Kisko sandesh bhejna hai?', needs: 'contact', intent: 'message');
        }
        final message = body['message'];
        if (needs == 'message' || message is! String || message.trim().isEmpty) {
          return const AskAgain('Kya sandesh bhejna hai?', needs: 'message', intent: 'message');
        }
        return SendMessageConfirm(contact, message.length > 1000 ? message.substring(0, 1000) : message);

      case 'call':
        if (contact == null && heardName != null) return ContactNotSaved(heardName);
        if (contact == null || needs == 'contact') {
          return const AskAgain('Kisko phone karna hai?', needs: 'contact', intent: 'call');
        }
        return CallConfirm(contact);

      case 'youtube':
      case 'search':
      case 'maps':
        final query = body['query'];
        if (query is! String || query.trim().isEmpty || needs == 'query') {
          return AskAgain(
            intent == 'maps' ? 'Kahan jaana hai?' : 'Kya dhundna ya chalana hai?',
            needs: 'query',
            intent: intent as String,
          );
        }
        return OpenLinkConfirm(
          kind: intent as String,
          query: query,
          url: linkFor(intent, query, body['maps_mode']),
        );

      case 'how_to':
      case 'phone_setting':
        return _ask(text, language);

      default:
        // unknown, and features the web prototype does not show yet
        // (send_photo, send_voice, video_call, read_aloud, scam_check, add_contact).
        return const NotUnderstood();
    }
  }

  /// GET /api/health (no key needed). null = server not reachable.
  Future<Map<String, dynamic>?> health() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/health');
      return r.statusCode == 200 ? r.data : null;
    } on Object catch (e) {
      debugPrint('Saathi API /health: ${e.runtimeType}');
      return null;
    }
  }

  /// POST /api/scam-check. [outputLang]: en | hi | hinglish. null = request failed.
  Future<TextCheck?> checkText(String text, {String outputLang = 'hinglish'}) async {
    final body = await _post('/scam-check', {'text': text, 'output_text_lang': outputLang});
    if (body == null || body['allowed'] is! bool) return null;
    return TextCheck(
      text: body['text'] is String ? body['text'] as String : text,
      allowed: body['allowed'] as bool,
      reasonText: body['reason_text'] is String ? body['reason_text'] as String : null,
    );
  }

  /// POST /api/contact/parse. null = request failed.
  Future<ParsedContact?> parseContact(String text, {String? countryHint}) async {
    final body = await _post('/contact/parse', {
      'text': text,
      if (countryHint != null && countryHint.trim().isNotEmpty) 'country_hint': countryHint,
    });
    if (body == null || body['valid'] is! bool) return null;
    String? s(String key) => body[key] is String ? body[key] as String : null;
    return ParsedContact(
      valid: body['valid'] as bool,
      name: s('name'),
      phoneE164: s('phone_e164'),
      country: s('country'),
      readback: s('readback'),
      needs: s('needs'),
      countryGuessed: body['country_guessed'] == true,
    );
  }

  /// POST /api/ask directly ("kaise karte hain?"), e.g. from a lessons screen.
  Future<IntentResult> ask(String question, {required String language}) => _ask(question, language);

  /// "Kaise karte hain?" -> POST /api/ask. Falls back to the built-in lesson on failure.
  Future<IntentResult> _ask(String question, String language) async {
    final body = await _post(
      '/ask',
      {'question': question, 'output_text_lang': language == 'hindi' ? 'hi' : 'hinglish'},
      timeout: Round2Config.askTimeout,
    );
    if (body == null) return const TeachLesson('send_message');

    final kind = body['kind'];
    final task = body['task'] is String ? body['task'] as String : null;
    if (kind == 'money_blocked') {
      return MoneyBlocked(suggestAlert: body['suggest_alert'] == true);
    }
    if (kind == 'unknown' || kind is! String) return const NotUnderstood();
    // The built-in lessons have hand-made phone mock-ups: prefer them.
    if (task == 'send_message') return const TeachLesson('send_message');
    if (task == 'call') return const TeachLesson('call');

    final steps = <String>[
      for (final s in (body['steps'] as List? ?? const []))
        if (s is Map && s['text'] is String && (s['text'] as String).trim().isNotEmpty) s['text'] as String,
    ];
    final video = body['video'];
    final videoUrl = video is Map && video['url'] is String ? video['url'] as String : null;
    // A phone setting is useful even without steps (AI off): the app opens / names the setting.
    if (steps.isEmpty && videoUrl == null && kind != 'phone_setting') return const NotUnderstood();
    return ApiLesson(
      kind: kind,
      task: task,
      title: body['title'] is String ? body['title'] as String : 'Seekhiye',
      steps: steps,
      videoUrl: videoUrl,
      openSettings: body['open_settings'] is String ? body['open_settings'] as String : null,
    );
  }

  /// POST with one retry on network errors (not on 4xx answers). null = failed.
  Future<Map<String, dynamic>?> _post(String path, Map<String, dynamic> data, {Duration? timeout}) async {
    for (var attempt = 0; attempt <= Round2Config.maxRetries; attempt++) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          path,
          data: data,
          options: timeout == null ? null : Options(receiveTimeout: timeout, sendTimeout: timeout),
        );
        if (kDebugMode) {
          final d = response.data;
          debugPrint('Saathi API $path: HTTP ${response.statusCode} '
              '${d?['intent'] ?? d?['kind'] ?? ''}');
        }
        if (response.statusCode == 200 && response.data != null) return response.data;
        return null;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status != null) {
          // 400/401/422/429/500: retrying will not help. Log the error code, never the text.
          final err = e.response?.data is Map ? (e.response!.data as Map)['error'] : null;
          debugPrint('Saathi API $path: HTTP $status ${err ?? ''}');
          return null;
        }
        if (attempt == Round2Config.maxRetries) {
          debugPrint('Saathi API $path: ${e.type.name}');
          return null;
        }
      } on Object catch (e) {
        debugPrint('Saathi API $path: ${e.runtimeType}');
        return null;
      }
    }
    return null;
  }

  /// The words in [text] that named [contact] (its name, relation or an alias), in the
  /// original spelling, so the backend can find and mask them. null if not in the text.
  static String? _phraseInText(String text, LocalContact contact) {
    final lower = text.toLowerCase();
    final terms = <String>{contact.name, contact.relation, ...contact.aliases}
        .map((t) => t.trim())
        .where((t) => t.length >= 2)
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length)); // longest first: "Sharma ji" before "Sharma"
    for (final term in terms) {
      final i = lower.indexOf(term.toLowerCase());
      if (i >= 0) return text.substring(i, i + term.length);
    }
    return null;
  }

  static String _titleCase(String s) => s
      .trim()
      .split(RegExp(r'\s+'))
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  /// YouTube / Google / Maps link for a query (also used for follow-up answers).
  static Uri linkFor(String intent, String query, Object? mapsMode) {
    switch (intent) {
      case 'youtube':
        return Uri.https('www.youtube.com', '/results', {'search_query': query});
      case 'maps':
        return mapsMode == 'directions'
            ? Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': query})
            : Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
      default:
        return Uri.https('www.google.com', '/search', {'q': query});
    }
  }
}
