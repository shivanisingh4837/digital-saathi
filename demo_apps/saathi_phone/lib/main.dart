import 'package:flutter/material.dart';

import 'demo_ui.dart';
import 'dialer_app.dart';
import 'messages_app.dart';

// On Android each demo app has its own activity and entrypoint:
//   "Saathi Messages" -> messagesMain()     "Saathi Dialer" -> dialerMain()
// (see android/app/src/main/kotlin/.../DemoActivities.kt).

@pragma('vm:entry-point')
void messagesMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MessagesApp());
}

@pragma('vm:entry-point')
void dialerMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DialerApp());
}

/// Default entrypoint, used only when previewing on web/desktop.
/// /?app=messages or /?app=dialer opens that app directly (see LaunchChannel.fromWebUrl);
/// otherwise a picker lets you open either one.
void main() {
  final app = Uri.base.queryParameters['app'];
  if (app == 'messages') return messagesMain();
  if (app == 'dialer') return dialerMain();
  runApp(const _Picker());
}

class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: demoTheme(DemoColors.messages),
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Saathi demo phone')),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                BigButton(
                  label: 'Saathi Messages',
                  icon: Icons.sms_rounded,
                  color: DemoColors.messages,
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const MessagesHome())),
                ),
                const SizedBox(height: 16),
                BigButton(
                  label: 'Saathi Dialer',
                  icon: Icons.call_rounded,
                  color: DemoColors.dialer,
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const DialerHome())),
                ),
              ]),
            ),
          ),
        ),
      );
}
