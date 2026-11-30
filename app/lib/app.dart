import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controllers/saathi_controller.dart';
import 'screens/saathi_screens.dart';
import 'strings_hi.dart';
import 'theme/saathi_theme.dart';
import 'widgets/debug_state_switcher.dart';
import 'widgets/saathi_button.dart';
import 'widgets/saathi_logo.dart';

class SaathiApp extends StatelessWidget {
  const SaathiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '${StringsHi.appName} — ${StringsHi.tagline}',
      debugShowCheckedModeBanner: false,
      theme: buildSaathiTheme(),
      home: const SaathiShell(),
    );
  }
}

/// App.tsx: centred 480px "device" frame on laptops, full screen on phones,
/// logo + persistent Ruko in the header, hidden debug switcher.
class SaathiShell extends StatefulWidget {
  const SaathiShell({super.key});

  @override
  State<SaathiShell> createState() => _SaathiShellState();
}

class _SaathiShellState extends State<SaathiShell> {
  final SaathiController c = SaathiController();

  @override
  void initState() {
    super.initState();
    c.start();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _openDebug() => showDebugStateSwitcher(context, c);

  bool get _showHeaderStop =>
      c.state != SaathiState.splash &&
      c.state != SaathiState.home &&
      c.state != SaathiState.listening &&
      c.state != SaathiState.lessonStep &&
      c.state != SaathiState.askAgain;

  Widget _device() {
    return AuroraBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => Column(
            children: [
              if (c.state != SaathiState.splash)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SaathiLogo(
                          size: LogoSize.sm,
                          onLongPress: _openDebug,
                          semanticLabel: StringsHi.appName,
                        ),
                        if (_showHeaderStop)
                          SaathiButton(
                            label: StringsHi.common.stopButton,
                            semanticLabel: StringsHi.common.stopSemantics,
                            icon: Icons.stop_rounded,
                            onPressed: c.home,
                            variant: SaathiButtonVariant.danger,
                            fullWidth: false,
                            compact: true,
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(child: SaathiStateView(c: c, onLogoLongPress: _openDebug)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyD, shift: true): _openDebug,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: StudioBackdrop(
            child: LayoutBuilder(
              builder: (context, box) {
                // Phones: full screen. Laptops (>= 640 wide): centred 480px device.
                if (box.maxWidth < 640) return _device();
                final h = (box.maxHeight - 48).clamp(560.0, 920.0);
                return Center(
                  child: Container(
                    width: 480,
                    height: h,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(42),
                      border: Border.all(color: SaathiColors.white.op(0.15), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.op(0.65),
                          blurRadius: 90,
                          offset: const Offset(0, 36),
                          spreadRadius: -12,
                        ),
                      ],
                    ),
                    child: ClipRRect(borderRadius: BorderRadius.circular(40), child: _device()),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
