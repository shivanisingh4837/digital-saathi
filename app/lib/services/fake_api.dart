import '../models/local_contact.dart';
import 'api.dart';

class FakeSaathiApi implements SaathiApi {
  @override
  Future<IntentResult> understand(
    String text, {
    LocalContact? matchedContact,
    String? contactPhrase,
    required String language,
    required String platform,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final lower = text.toLowerCase();
    if (['paise', 'rupaye', 'upi', 'paytm', 'otp', 'pin', 'bank', 'balance']
        .any(lower.contains)) {
      return const MoneyBlocked(suggestAlert: true);
    }
    if (['bhajan', 'gaane', 'gaana', 'youtube'].any(lower.contains)) {
      return OpenLinkConfirm(
        kind: 'youtube',
        query: text,
        url: Uri.https('www.youtube.com', '/results', {'search_query': text}),
      );
    }
    if (lower.contains('wifi') || lower.contains('wi-fi')) {
      return const ApiLesson(
        kind: 'phone_setting',
        task: 'wifi',
        title: 'Wi-Fi chalu karna',
        steps: ['Screen ko upar se neeche kheenchiye.', 'Wi-Fi wale button ko dabaiye.'],
        openSettings: 'android.settings.panel.action.WIFI',
      );
    }
    if (lower.contains('photo') && lower.contains('kaise')) {
      return const ApiLesson(
        kind: 'saathi_lesson',
        task: 'send_photo',
        title: 'Photo bhejna',
        steps: ['Saathi se boliye: Priya ko photo bhejo.', 'Jo photo bhejni hai, us par dabaiye.'],
        videoUrl: 'https://www.youtube.com/@WhatsApp/search?query=how%20to%20send%20photos',
      );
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
