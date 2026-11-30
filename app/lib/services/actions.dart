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

/// YouTube / Google / Maps / lesson videos. Web: new tab (must be called from a tap,
/// or the browser blocks it). Android: the matching app if installed, else the browser.
class LinkLauncher {
  static Future<bool> open(Uri url) => launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
}
