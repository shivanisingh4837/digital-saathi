import 'package:digital_saathi/widgets/guide_highlight.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _ring = ValueKey('guide-ring');
const _tag = ValueKey('guide-tag');

Widget _app({required String? target, required VoidCallback onSend, required VoidCallback onCall}) => MaterialApp(
      home: Scaffold(
        body: GuideHighlight(
          targetLabel: target,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 120),
              ElevatedButton(onPressed: onSend, child: const Text('Bhejein')),
              const SizedBox(height: 60),
              // Icon-only button: its accessible name comes from the tooltip, like the dialer.
              FloatingActionButton(tooltip: 'Call', onPressed: onCall, child: const Icon(Icons.call)),
            ],
          ),
        ),
      ),
    );

/// The ring pulses forever, so never pumpAndSettle: step past the 250 ms locate timer.
Future<void> _settleGuide(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('rings the button found by its visible text in the accessibility tree', (tester) async {
    var sent = 0;
    await tester.pumpWidget(_app(target: 'Bhejein', onSend: () => sent++, onCall: () {}));
    await _settleGuide(tester);

    expect(find.byKey(_ring), findsOneWidget);
    expect(find.byKey(_tag), findsOneWidget);
    final ring = tester.getRect(find.byKey(_ring));
    final why = 'ring=$ring send=${tester.getRect(find.byType(ElevatedButton))} '
        'call=${tester.getRect(find.byType(FloatingActionButton))}';
    expect(ring.contains(tester.getCenter(find.byType(ElevatedButton))), isTrue, reason: why);
    expect(ring.contains(tester.getCenter(find.byType(FloatingActionButton))), isFalse, reason: why);

    // The overlay ignores pointers: the tap reaches the real button.
    await tester.tap(find.byType(ElevatedButton));
    expect(sent, 1);
  });

  testWidgets('finds an icon-only button by its tooltip, and follows a target change', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(target: 'Bhejein', onSend: () {}, onCall: () => calls++));
    await _settleGuide(tester);
    await tester.pumpWidget(_app(target: 'Call', onSend: () {}, onCall: () => calls++));
    await _settleGuide(tester);

    final ring = tester.getRect(find.byKey(_ring));
    final why = 'ring=$ring send=${tester.getRect(find.byType(ElevatedButton))} '
        'call=${tester.getRect(find.byType(FloatingActionButton))}';
    expect(ring.contains(tester.getCenter(find.byType(FloatingActionButton))), isTrue, reason: why);
    expect(ring.contains(tester.getCenter(find.byType(ElevatedButton))), isFalse, reason: why);

    await tester.tap(find.byType(FloatingActionButton));
    expect(calls, 1);
  });

  testWidgets('no target, or a name not on screen: no ring', (tester) async {
    await tester.pumpWidget(_app(target: null, onSend: () {}, onCall: () {}));
    await _settleGuide(tester);
    expect(find.byKey(_ring), findsNothing);

    await tester.pumpWidget(_app(target: 'Call kaatein', onSend: () {}, onCall: () {}));
    await _settleGuide(tester);
    expect(find.byKey(_ring), findsNothing);
  });
}
