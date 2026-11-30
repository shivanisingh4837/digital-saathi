import 'package:flutter/material.dart';

import 'demo_ui.dart';
import 'launch_data.dart';

class MessagesApp extends StatelessWidget {
  const MessagesApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Saathi Messages',
        debugShowCheckedModeBanner: false,
        theme: demoTheme(DemoColors.messages),
        home: const MessagesHome(),
      );
}

class MessagesHome extends StatefulWidget {
  const MessagesHome({super.key});

  @override
  State<MessagesHome> createState() => _MessagesHomeState();
}

class _MessagesHomeState extends State<MessagesHome> {
  LaunchData? _launch;

  @override
  void initState() {
    super.initState();
    LaunchChannel.initial().then((data) {
      if (mounted) setState(() => _launch = data);
    });
    LaunchChannel.listen((data) {
      if (mounted) setState(() => _launch = data);
    });
  }

  @override
  Widget build(BuildContext context) {
    final launch = _launch;
    if (launch == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (launch.hasTarget) {
      return ThreadScreen(
        key: ValueKey(launch.raw ?? launch.title),
        data: launch,
        onClose: () => setState(() => _launch = LaunchData.empty),
      );
    }
    return InboxScreen(onOpen: (data) => setState(() => _launch = data));
  }
}

const _sampleThreads = [
  LaunchData(name: 'Rahul', relation: 'Beta', phone: '+91 98765 43210', raw: 'sample-rahul'),
  LaunchData(name: 'Priya', relation: 'Beti', phone: '+91 91234 56780', raw: 'sample-priya'),
  LaunchData(name: 'Dr. Sharma', relation: 'Doctor', phone: '+91 99887 76655', raw: 'sample-doctor'),
];

const _sampleLast = {
  'Rahul': 'Papa, shaam ko call karta hoon.',
  'Priya': 'Dawai time pe le lena!',
  'Dr. Sharma': 'Agli appointment Somvaar 11 baje.',
};

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key, required this.onOpen});
  final ValueChanged<LaunchData> onOpen;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Saathi Messages', style: TextStyle(fontWeight: FontWeight.w700)),
          backgroundColor: DemoColors.messages,
          foregroundColor: Colors.white,
        ),
        body: Column(children: [
          const DemoStrip(),
          Expanded(
            child: ListView.separated(
              itemCount: _sampleThreads.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
              itemBuilder: (context, i) {
                final t = _sampleThreads[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: ContactAvatar(label: t.title, color: DemoColors.messages, radius: 26),
                  title: Text('${t.name} (${t.relation})',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  subtitle: Text(_sampleLast[t.name] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => onOpen(t),
                );
              },
            ),
          ),
        ]),
      );
}

class _Bubble {
  const _Bubble(this.text, {required this.mine});
  final String text;
  final bool mine;
}

class ThreadScreen extends StatefulWidget {
  const ThreadScreen({super.key, required this.data, required this.onClose});
  final LaunchData data;
  final VoidCallback onClose;

  @override
  State<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<ThreadScreen> {
  late final TextEditingController _draft = TextEditingController(text: widget.data.body ?? '');
  late final List<_Bubble> _bubbles = [
    if (_sampleLast[widget.data.name] != null) _Bubble(_sampleLast[widget.data.name]!, mine: false),
  ];
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _draft.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _bubbles.add(_Bubble(text, mine: true));
      _draft.clear();
      _sent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final subtitle = [if (d.relation?.isNotEmpty == true) d.relation!, if (d.phone?.isNotEmpty == true) d.phone!]
        .join(' • ');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: DemoColors.messages,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: d.fromSaathi ? backToSaathi : widget.onClose,
        ),
        titleSpacing: 0,
        title: Row(children: [
          ContactAvatar(label: d.title, color: Colors.white, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.white70)),
            ]),
          ),
        ]),
      ),
      body: Column(children: [
        const DemoStrip(),
        if (d.fromSaathi)
          const Padding(padding: EdgeInsets.only(top: 10), child: FromSaathiChip()),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Center(child: Text('Aaj', style: TextStyle(color: DemoColors.muted))),
              const SizedBox(height: 12),
              for (final b in _bubbles) _BubbleView(bubble: b),
              if (_sent) ...[
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text('✓✓ Bhej diya (demo)', style: TextStyle(fontSize: 13, color: DemoColors.muted)),
                ),
              ],
            ],
          ),
        ),
        if (_sent && d.fromSaathi)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: BigButton(
              label: 'Saathi par wapas jaayein',
              icon: Icons.arrow_back_rounded,
              onPressed: backToSaathi,
              color: DemoColors.messages,
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  controller: _draft,
                  minLines: 1,
                  maxLines: 5,
                  style: const TextStyle(fontSize: 18),
                  decoration: InputDecoration(
                    hintText: 'Sandesh likhein',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                iconSize: 28,
                style: IconButton.styleFrom(
                  backgroundColor: DemoColors.messages,
                  minimumSize: const Size(56, 56),
                ),
                tooltip: 'Bhejein',
                onPressed: _draft.text.trim().isEmpty ? null : _send,
                icon: const Icon(Icons.send_rounded, color: Colors.white),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BubbleView extends StatelessWidget {
  const _BubbleView({required this.bubble});
  final _Bubble bubble;

  @override
  Widget build(BuildContext context) => Align(
        alignment: bubble.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: const BoxConstraints(maxWidth: 290),
          decoration: BoxDecoration(
            color: bubble.mine ? const Color(0xffd6f5d7) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: bubble.mine ? null : Border.all(color: const Color(0xffe1e7e5)),
          ),
          child: Text(bubble.text, style: const TextStyle(fontSize: 18, color: DemoColors.ink, height: 1.35)),
        ),
      );
}
