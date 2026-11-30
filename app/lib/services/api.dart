import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/round2_config.dart';
import '../models/local_contact.dart';
import 'fake_api.dart';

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

class TeachLesson extends IntentResult {
  const TeachLesson(this.lesson);
  final String lesson;
}

class MoneyBlocked extends IntentResult {
  const MoneyBlocked({this.suggestAlert = false, this.reason});
  final bool suggestAlert;
  final String? reason;
}

class AskAgain extends IntentResult {
  const AskAgain(this.prompt, {this.needs});
  final String prompt;
  final String? needs;
}

class NotUnderstood extends IntentResult {
  const NotUnderstood();
}

class ServerError extends IntentResult {
  const ServerError();
}

abstract class SaathiApi {
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    required String language,
    required String platform,
  });

}

SaathiApi createSaathiApi() {
  const fake = bool.fromEnvironment('FAKE_API');
  if (fake) return FakeSaathiApi();
  final base = Round2Config.apiBaseUrl(isWeb: kIsWeb, baseUri: Uri.base);
  return HttpSaathiApi(base);
}

class HttpSaathiApi implements SaathiApi {
  HttpSaathiApi(String baseUrl)
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: Round2Config.requestTimeout,
          receiveTimeout: Round2Config.requestTimeout,
          sendTimeout: Round2Config.requestTimeout,
          headers: const {'X-Saathi-Version': '0.2.0'},
        ));

  final Dio _dio;
  static const _knownIntents = {
    'send_message', 'call', 'how_to', 'money_blocked', 'unknown'
  };

  @override
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    required String language,
    required String platform,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const NotUnderstood();
    final capped = trimmed.length > 500 ? trimmed.substring(0, 500) : trimmed;
    Map<String, dynamic>? body;
    for (var attempt = 0; attempt <= Round2Config.maxRetries; attempt++) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          '/understand',
          data: {
            'text': capped,
            'language': language,
            'platform': platform,
            if (matchedContact != null) 'matched_contact': matchedContact.toApiContext(),
          },
        );
        if (response.statusCode == 200 && response.data != null) {
          body = response.data;
          break;
        }
      } on DioException {
        if (attempt == Round2Config.maxRetries) return const ServerError();
      } on Object {
        return const ServerError();
      }
    }
    if (body == null) return const ServerError();
    return _map(body, matchedContact);
  }

  IntentResult _map(Map<String, dynamic> body, LocalContact? contact) {
    final intent = body['intent'];
    if (intent is! String || !_knownIntents.contains(intent)) return const NotUnderstood();
    final needs = body['needs'];
    if (needs != null && needs is! String) return const NotUnderstood();
    final sayHi = body['say_hi'];
    if (sayHi != null && (sayHi is! String || sayHi.length > 300)) return const NotUnderstood();

    if (intent == 'money_blocked') {
      return MoneyBlocked(
        suggestAlert: body['suggest_alert'] == true,
        reason: body['reason'] is String ? body['reason'] as String : null,
      );
    }
    if (intent == 'how_to') {
      final lesson = body['lesson'];
      if (lesson is! String || !{'send_message', 'call'}.contains(lesson)) return const NotUnderstood();
      return TeachLesson(lesson);
    }
    if (intent == 'send_message' || intent == 'call') {
      if (needs == 'contact' || contact == null) {
        return AskAgain(sayHi is String && sayHi.isNotEmpty ? sayHi : 'Kisko?', needs: 'contact');
      }
      if (intent == 'call') return CallConfirm(contact);
      if (needs == 'message') {
        return AskAgain(sayHi is String && sayHi.isNotEmpty ? sayHi : 'Kya sandesh bhejna hai?', needs: 'message');
      }
      final message = body['message'];
      if (message is! String || message.trim().isEmpty || message.length > 1000) {
        return const NotUnderstood();
      }
      return SendMessageConfirm(contact, message);
    }
    return const NotUnderstood();
  }

}
