import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Thrown when the mic / speech recogniser can't be used
/// (no permission, unsupported browser such as Firefox).
class VoiceUnavailable implements Exception {}

abstract class ListenHandle {
  void stop();
}

/// speech_to_text (hi-IN) + flutter_tts (hi-IN, slow).
/// --dart-define=SIMULATE_VOICE=true types the sample phrase word by word
/// instead of using the mic (handy for screen recordings and demos without a mic).
class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  static const bool simulate = bool.fromEnvironment('SIMULATE_VOICE');

  bool _sttTried = false;
  bool _sttReady = false;
  VoidCallback? _onSttEnded;
  Completer<void>? _speaking;

  Future<void> init() async {
    try {
      await _tts.setLanguage('hi-IN');
      // flutter_tts rates differ by platform: web ~1.0 is normal, Android ~0.5 is normal.
      await _tts.setSpeechRate(kIsWeb ? 0.9 : 0.42);
      await _tts.setPitch(1.0);
      _tts.setCompletionHandler(_speechDone);
      _tts.setCancelHandler(_speechDone);
      _tts.setErrorHandler((_) => _speechDone());
    } catch (_) {
      // TTS missing: lines are still shown on screen.
    }
  }

  void _speechDone() {
    final c = _speaking;
    _speaking = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Speaks [text] and completes when finished (or after a safety timeout),
  /// so the controller never starts listening while Saathi is talking.
  Future<void> speak(String text) async {
    await stopSpeaking();
    final c = Completer<void>();
    _speaking = c;
    try {
      await _tts.speak(text);
    } catch (_) {
      _speechDone();
    }
    final ms = (text.length * 90).clamp(1500, 9000) + 1500;
    return c.future.timeout(Duration(milliseconds: ms), onTimeout: () {});
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _speechDone();
  }

  Future<ListenHandle> listen({
    required String simulatedPhrase,
    required void Function(String partial) onPartial,
    required void Function(String finalText) onFinal,
  }) async {
    if (simulate) return _SimulatedListen(simulatedPhrase, onPartial, onFinal);

    if (!_sttTried) {
      _sttTried = true;
      try {
        _sttReady = await _stt.initialize(
          onError: (_) => _onSttEnded?.call(),
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') _onSttEnded?.call();
          },
        );
      } catch (_) {
        _sttReady = false;
      }
    }
    if (!_sttReady) throw VoiceUnavailable();

    var last = '';
    var finished = false;
    void finish() {
      if (finished) return;
      finished = true;
      _onSttEnded = null;
      onFinal(last);
    }

    _onSttEnded = finish;
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        if (finished) return;
        last = r.recognizedWords;
        onPartial(last);
        if (r.finalResult) finish();
      },
      listenOptions: SpeechListenOptions(
        localeId: kIsWeb ? 'hi-IN' : 'hi_IN',
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3), // longer pause for older users
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
    return _RealListen(() {
      finished = true;
      _onSttEnded = null;
      _stt.cancel();
    });
  }
}

class _RealListen implements ListenHandle {
  _RealListen(this._stop);
  final VoidCallback _stop;
  @override
  void stop() => _stop();
}

/// Port of startListeningStub(): reveals the phrase word by word.
class _SimulatedListen implements ListenHandle {
  _SimulatedListen(String phrase, void Function(String) onPartial, void Function(String) onFinal) {
    final words = phrase.trim().split(RegExp(r'\s+'));
    for (var i = 0; i < words.length; i++) {
      _timers.add(Timer(Duration(milliseconds: 750 + i * 290), () {
        onPartial(words.sublist(0, i + 1).join(' '));
      }));
    }
    _timers.add(Timer(Duration(milliseconds: 750 + words.length * 290 + 650), () => onFinal(phrase)));
  }

  final List<Timer> _timers = [];

  @override
  void stop() {
    for (final t in _timers) {
      t.cancel();
    }
  }
}
