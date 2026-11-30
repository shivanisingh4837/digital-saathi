import 'package:flutter/material.dart';

import 'app.dart';

/// Run:
///   flutter run -d chrome --dart-define=FAKE_API=true                 (no backend)
///   flutter run -d chrome --dart-define=FAKE_API=true --dart-define=SIMULATE_VOICE=true  (no mic)
///   flutter run -d chrome                                             (real backend at /api)
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SaathiApp());
}
