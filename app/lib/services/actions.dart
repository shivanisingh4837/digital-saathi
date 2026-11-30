import 'package:url_launcher/url_launcher.dart';

import '../models/local_contact.dart';

class ActionLauncher {
  static Uri messageDraft(LocalContact contact, String message) => Uri(
        scheme: 'sms',
        path: contact.phoneE164,
        queryParameters: {'body': message},
      );

  static Uri dial(LocalContact contact) => Uri(scheme: 'tel', path: contact.phoneE164);

  static Future<bool> openMessageDraft(LocalContact contact, String message) =>
      launchUrl(messageDraft(contact, message), mode: LaunchMode.externalApplication);

  static Future<bool> openDialer(LocalContact contact) =>
      launchUrl(dial(contact), mode: LaunchMode.externalApplication);
}
