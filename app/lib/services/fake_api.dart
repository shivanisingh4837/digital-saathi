import '../models/local_contact.dart';
import 'api.dart';

class FakeSaathiApi implements SaathiApi {
  @override
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    required String language,
    required String platform,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final lower = text.toLowerCase();
    if (['paise', 'rupaye', 'upi', 'paytm', 'otp', 'pin', 'bank', 'balance']
        .any(lower.contains)) {
      return const MoneyBlocked(suggestAlert: true);
    }
    if (lower.contains('sikhao') || lower.contains('kaise')) return const TeachLesson('send_message');
    if (lower.contains('call')) {
      if (matchedContact == null) return const AskAgain('Kisko phone karna hai?', needs: 'contact');
      return CallConfirm(matchedContact);
    }
    if (lower.contains('message') || lower.contains('bolo') || lower.contains('sms')) {
      if (matchedContact == null) return const AskAgain('Kisko sandesh bhejna hai?', needs: 'contact');
      final marker = RegExp(r'(?:bolo(?: ki)?|message bhejo|sms bhejo)', caseSensitive: false);
      final match = marker.firstMatch(text);
      final message = match == null ? '' : text.substring(match.end).trim();
      if (message.isEmpty) return const AskAgain('Kya sandesh bhejna hai?', needs: 'message');
      return SendMessageConfirm(matchedContact, message);
    }
    return const NotUnderstood();
  }
}

class SimulatedPhrases {
  static const _scenarios = [
    'Priya ko bolo ki main kal aaunga',
    'Rahul ko call karo',
    'Message bhejna sikhao',
    'OTP bata do',
  ];
  static int _i = 0;

  static String next() => _scenarios[_i++ % _scenarios.length];
  static String followUp() => 'Priya';
}
