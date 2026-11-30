import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Package name of Digital Saathi, used to tell whether Saathi opened us.
const saathiPackage = 'com.example.digital_saathi';

/// What the demo app was opened with.
///
/// Understands:
///   saathimessages://compose?to=+9198..&name=Rahul&relation=Beta&body=...
///   saathidialer://call?to=+9198..&name=Rahul&relation=Beta
///   sms:+9198..?body=...   smsto:+9198..   tel:+9198..
class LaunchData {
  const LaunchData({
    this.phone,
    this.name,
    this.relation,
    this.body,
    this.fromSaathi = false,
    this.raw,
  });

  final String? phone;
  final String? name;
  final String? relation;
  final String? body;
  final bool fromSaathi;
  final String? raw;

  static const empty = LaunchData();

  bool get hasTarget => _filled(phone) || _filled(name);

  /// Name if we have one, otherwise the number.
  String get title => _filled(name) ? name! : (phone ?? 'Unknown');

  static bool _filled(String? s) => s != null && s.trim().isNotEmpty;

  factory LaunchData.fromMap(Map<Object?, Object?>? map) {
    final raw = map?['data'] as String?;
    final extraBody = map?['body'] as String?;
    final referredBySaathi = map?['referrer'] == saathiPackage;
    if (raw == null || raw.isEmpty) {
      return LaunchData(body: extraBody, fromSaathi: referredBySaathi);
    }
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      return LaunchData(raw: raw, body: extraBody, fromSaathi: referredBySaathi);
    }
    final q = uri.queryParameters;
    switch (uri.scheme) {
      case 'saathimessages':
      case 'saathidialer':
        return LaunchData(
          phone: q['to'],
          name: q['name'],
          relation: q['relation'],
          body: q['body'] ?? extraBody,
          fromSaathi: true,
          raw: raw,
        );
      default: // sms:, smsto:, tel:
        final phone = Uri.decodeComponent(uri.path).split(',').first.trim();
        return LaunchData(
          phone: phone.isEmpty ? null : phone,
          body: q['body'] ?? extraBody,
          fromSaathi: referredBySaathi,
          raw: raw,
        );
    }
  }
}

/// Talks to DemoActivity on Android. On other platforms it reports no launch link.
class LaunchChannel {
  const LaunchChannel._();

  static const _channel = MethodChannel('saathi_demo/launch');

  static Future<LaunchData> initial() async {
    try {
      final map = await _channel.invokeMethod<Map<Object?, Object?>>('getLaunchData');
      return LaunchData.fromMap(map);
    } on MissingPluginException {
      return kIsWeb ? fromWebUrl(Uri.base) : LaunchData.empty;
    } on PlatformException {
      return LaunchData.empty;
    }
  }

  /// Web preview: simulates Saathi opening an app via the page URL, e.g.
  ///   /?app=messages&to=%2B919876543210&name=Rahul&relation=Beta&body=Namaste
  ///   /?app=dialer&to=%2B919876543210&name=Rahul&relation=Beta
  static LaunchData fromWebUrl(Uri url) {
    final q = Map<String, String>.of(url.queryParameters);
    final app = q.remove('app');
    if (app != 'messages' && app != 'dialer') return LaunchData.empty;
    final link = Uri(
      scheme: app == 'dialer' ? 'saathidialer' : 'saathimessages',
      host: app == 'dialer' ? 'call' : 'compose',
      queryParameters: q,
    );
    return LaunchData.fromMap({'data': link.toString()});
  }

  /// Called when Saathi opens an already-running demo app again.
  static void listen(void Function(LaunchData data) onLaunch) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewLaunch') {
        onLaunch(LaunchData.fromMap(call.arguments as Map<Object?, Object?>?));
      }
      return null;
    });
  }
}
