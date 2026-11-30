import 'dart:async';

import 'package:flutter/material.dart';

import 'demo_ui.dart';
import 'launch_data.dart';

class DialerApp extends StatelessWidget {
  const DialerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Saathi Dialer',
        debugShowCheckedModeBanner: false,
        theme: demoTheme(DemoColors.dialer),
        home: const DialerHome(),
      );
}

class DialerHome extends StatefulWidget {
  const DialerHome({super.key});

  @override
  State<DialerHome> createState() => _DialerHomeState();
}

class _DialerHomeState extends State<DialerHome> {
  LaunchData? _launch;
  LaunchData? _inCall;

  @override
  void initState() {
    super.initState();
    LaunchChannel.initial().then((data) {
      if (mounted) setState(() => _launch = data);
    });
    LaunchChannel.listen((data) {
      if (mounted) {
        setState(() {
          _launch = data;
          _inCall = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final launch = _launch;
    if (launch == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final inCall = _inCall;
    if (inCall != null) {
      return CallScreen(
        key: ValueKey(inCall),
        data: inCall,
        onFinished: () => setState(() {
          _inCall = null;
          _launch = LaunchData.empty;
        }),
      );
    }
    if (launch.hasTarget) {
      return CallReadyScreen(data: launch, onCall: () => setState(() => _inCall = launch));
    }
    return KeypadScreen(onCall: (number) => setState(() => _inCall = LaunchData(phone: number, raw: number)));
  }
}

PreferredSizeWidget _dialerBar(String title) => AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      backgroundColor: DemoColors.dialer,
      foregroundColor: Colors.white,
    );

/// Opened by Saathi: contact + number already filled in, one big call button.
class CallReadyScreen extends StatelessWidget {
  const CallReadyScreen({super.key, required this.data, required this.onCall});
  final LaunchData data;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: _dialerBar('Saathi Dialer'),
        body: Column(children: [
          const DemoStrip(),
          const SizedBox(height: 16),
          if (data.fromSaathi) const FromSaathiChip(),
          const Spacer(),
          ContactAvatar(label: data.title, color: DemoColors.dialer, radius: 52),
          const SizedBox(height: 18),
          Text(data.title,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: DemoColors.ink)),
          if (data.relation?.isNotEmpty == true)
            Text(data.relation!, style: const TextStyle(fontSize: 18, color: DemoColors.muted)),
          if (data.phone?.isNotEmpty == true && data.name?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(data.phone!, style: const TextStyle(fontSize: 20, color: DemoColors.muted)),
          ],
          const Spacer(),
          const Text('Call karne ke liye hara button dabayein',
              style: TextStyle(fontSize: 16, color: DemoColors.muted)),
          const SizedBox(height: 16),
          _RoundCallButton(color: DemoColors.callGreen, icon: Icons.call_rounded, label: 'Call', onPressed: onCall),
          const SizedBox(height: 40),
        ]),
      );
}

/// Opened from the launcher: a plain keypad.
class KeypadScreen extends StatefulWidget {
  const KeypadScreen({super.key, required this.onCall});
  final ValueChanged<String> onCall;

  @override
  State<KeypadScreen> createState() => _KeypadScreenState();
}

class _KeypadScreenState extends State<KeypadScreen> {
  String _number = '';

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: _dialerBar('Saathi Dialer'),
        body: SafeArea(
          child: Column(children: [
            const DemoStrip(),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(children: [
                Expanded(
                  child: Text(
                    _number.isEmpty ? 'Number dabayein' : _number,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: _number.isEmpty ? 20 : 32,
                      fontWeight: FontWeight.w600,
                      color: _number.isEmpty ? DemoColors.muted : DemoColors.ink,
                    ),
                  ),
                ),
                if (_number.isNotEmpty)
                  IconButton(
                    tooltip: 'Mitaayein',
                    icon: const Icon(Icons.backspace_outlined),
                    onPressed: () => setState(() => _number = _number.substring(0, _number.length - 1)),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 32),
              childAspectRatio: 1.6,
              children: [
                for (final k in _keys)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _number += k),
                    child: Center(
                      child: Text(k, style: const TextStyle(fontSize: 30, color: DemoColors.ink)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _RoundCallButton(
              color: DemoColors.callGreen,
              icon: Icons.call_rounded,
              label: 'Call',
              onPressed: _number.isEmpty ? null : () => widget.onCall(_number),
            ),
            const SizedBox(height: 32),
          ]),
        ),
      );
}

enum _CallPhase { ringing, connected, ended }

/// Pretend call: rings, "connects", counts time, can be ended.
class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.data, required this.onFinished});
  final LaunchData data;
  final VoidCallback onFinished;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  _CallPhase _phase = _CallPhase.ringing;
  int _seconds = 0;
  Timer? _ringTimer;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _ringTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() => _phase = _CallPhase.connected);
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
    });
  }

  @override
  void dispose() {
    _ringTimer?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  void _end() {
    _ringTimer?.cancel();
    _clock?.cancel();
    setState(() => _phase = _CallPhase.ended);
  }

  String get _duration =>
      '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final status = switch (_phase) {
      _CallPhase.ringing => 'Ghanti baj rahi hai…',
      _CallPhase.connected => 'Baat ho rahi hai  $_duration',
      _CallPhase.ended => 'Call khatam  $_duration',
    };
    return Scaffold(
      backgroundColor: const Color(0xff16324f),
      body: SafeArea(
        child: Column(children: [
          const DemoStrip(),
          const SizedBox(height: 16),
          if (d.fromSaathi) const FromSaathiChip(),
          const Spacer(),
          ContactAvatar(label: d.title, color: Colors.white, radius: 56),
          const SizedBox(height: 20),
          Text(d.title, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
          if (d.phone?.isNotEmpty == true && d.name?.isNotEmpty == true)
            Text(d.phone!, style: const TextStyle(fontSize: 18, color: Colors.white70)),
          const SizedBox(height: 16),
          Text(status, style: const TextStyle(fontSize: 20, color: Colors.white)),
          const Spacer(),
          if (_phase != _CallPhase.ended)
            _RoundCallButton(
              color: DemoColors.endRed,
              icon: Icons.call_end_rounded,
              label: 'Call kaatein',
              labelColor: Colors.white,
              onPressed: _end,
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: d.fromSaathi
                  ? BigButton(
                      label: 'Saathi par wapas jaayein',
                      icon: Icons.arrow_back_rounded,
                      onPressed: backToSaathi,
                      color: DemoColors.callGreen,
                    )
                  : BigButton(
                      label: 'Theek hai',
                      icon: Icons.check_rounded,
                      onPressed: widget.onFinished,
                      color: DemoColors.callGreen,
                    ),
            ),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

class _RoundCallButton extends StatelessWidget {
  const _RoundCallButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.labelColor = DemoColors.ink,
  });
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color labelColor;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 84,
          height: 84,
          child: FloatingActionButton.large(
            heroTag: null,
            backgroundColor: onPressed == null ? Colors.grey : color,
            foregroundColor: Colors.white,
            shape: const CircleBorder(),
            onPressed: onPressed,
            child: Icon(icon, size: 38),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: labelColor)),
      ]);
}
