import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/local_contact.dart';
import '../config/round2_config.dart';
import '../services/actions.dart';
import '../services/api.dart';
import '../services/contact_matcher.dart';
import '../services/fake_api.dart';
import '../services/profile_store.dart';
import '../services/voice_form.dart';
import '../services/voice.dart';
import '../strings_hi.dart';

enum SaathiState {
  splash,
  setupProfile,
  setupContacts,
  home,
  listening,
  thinking,
  confirm,
  teachCard,
  lessonStep,
  lessonDone,
  moneyBlocked,
  askAgain,
  notUnderstood,
  error,
  demoMessages,
  demoDialer,
}

enum ConfirmAnswer { yes, edit, no }
/// What the elder said on the home screen while it waits after a silence.
enum ReadyAnswer { yes, no, command, unclear }

/// What the elder said on a lesson screen.
enum LessonCommand { next, repeat, back, video, stop, no }

enum ConfirmAction { message, call, link }

class SaathiController extends ChangeNotifier {
  SaathiController({VoiceService? voice, SaathiApi? api, ProfileStore? profileStore})
      : voice = voice ?? VoiceService(),
        api = api ?? createSaathiApi(),
        profileStore = profileStore ?? ProfileStore();

  final VoiceService voice;
  final SaathiApi api;
  final ProfileStore profileStore;
  final ContactMatcher contactMatcher = ContactMatcher();

  SaathiState state = SaathiState.splash;
  String transcript = '';
  String confirmQuery = '';
  ConfirmAction confirmAction = ConfirmAction.message;
  LocalContact? confirmContact;
  String confirmMessage = '';
  /// ConfirmAction.link: what to open on "Haan" (youtube | search | maps).
  Uri? confirmLink;
  String confirmLinkKind = '';
  /// Lesson from /api/ask (null = the built-in Messages lesson).
  List<LessonStepCopy>? _apiLessonSteps;
  String? lessonTitle;
  String? lessonVideoUrl;
  String setupName = '';
  int setupAge = 0;
  String setupLanguage = 'hinglish';
  SaathiProfile? profile;
  int lessonStepIndex = 0;
  bool lessonReturnedFromApp = false;
  bool demoCallStarted = false;
  bool demoCallEnded = false;
  /// Accessible name of the button the guide highlights right now (null = none).
  String? guideTarget;
  String? demoSentMessage;
  String askAgainPrompt = 'Kisko sandesh bhejna hai?';
  String askAgainNeed = 'contact';
  List<LocalContact> contactChoices = [];
  String errorText = StringsHi.error.speechText;
  bool splashLockedByDebug = false;

  String _pendingCommand = '';
  int _emptyRetries = 0;
  int _confirmRetries = 0;
  /// True while listening started by itself on the home screen (not by a mic tap):
  /// silence then just returns to the idle home screen.
  bool _autoListening = false;
  LocalContact? _pendingContact;
  String? _pendingIntent;   // intent of the pending follow-up (message, youtube, ...)
  int _token = 0;

  /// Home screen is quietly listening for "haan" / "Saathi" / a whole command (after a silence).
  bool homeWaiting = false;
  int _readyRounds = 0;
  static const _maxReadyRounds = 25; // ~3 minutes of silence, then wait for the mic button
  Timer? _splashTimer;
  ListenHandle? _listen;
  bool _disposed = false;

  List<LessonStepCopy> get lessonSteps => _apiLessonSteps ?? StringsHi.lesson.steps;
  bool get lessonHasVideo => lessonVideoUrl != null;
  List<LocalContact> get contacts => profile?.contacts ?? const [];
  String get language => profile?.language ?? setupLanguage;
  String get greeting => profile == null ? StringsHi.home.greeting : 'Namaste ${profile!.name} ji! Aaj main aapki kya madad karun?';

  void start() {
    unawaited(voice.init());
    unawaited(_loadProfileThenContinue());
  }

  Future<void> _loadProfileThenContinue() async {
    try {
      profile = await profileStore.load();
    } on Object {
      profile = null;
    }
    if (_disposed) return;
    _splashTimer = Timer(const Duration(seconds: 2), () {
      if (state == SaathiState.splash && !splashLockedByDebug) {
        state = profile == null ? SaathiState.setupProfile : SaathiState.home;
        _notify();
        if (state == SaathiState.home) unawaited(_greetThenListen(_token));
      }
    });
  }

  /// Debug-only flow log (shown in the `flutter run` terminal). Never logs what was said.
  void _log(String msg) {
    if (kDebugMode) debugPrint('[Saathi] $msg');
  }

  SaathiState? _loggedState;

  void _notify() {
    if (state != _loggedState) {
      _log('screen: ${_loggedState?.name} -> ${state.name}');
      _loggedState = state;
    }
    if (!_disposed) notifyListeners();
  }

  int _cancel() {
    _token++;
    homeWaiting = false;
    _endVoiceAsk(null);
    _listen?.stop();
    _listen = null;
    _splashTimer?.cancel();
    _splashTimer = null;
    unawaited(voice.stopSpeaking());
    return _token;
  }

  bool _alive(int t) => t == _token && !_disposed;
  void _say(String text) => unawaited(voice.speak(text));

  Future<void> _startListening(int t, String samplePhrase) async {
    try {
      final handle = await voice.listen(
        simulatedPhrase: samplePhrase,
        onPartial: (partial) {
          if (!_alive(t)) return;
          transcript = partial;
          _notify();
        },
        onFinal: (finalText) {
          _log('mic: final text received (chars=${finalText.length}, alive=${_alive(t)})');
          if (!_alive(t)) return;
          _listen = null;
          unawaited(processUserQuery(finalText));
        },
      );
      if (_alive(t)) {
        _listen = handle;
      } else {
        handle.stop();
      }
    } on VoiceUnavailable {
      _log('mic: speech recognition unavailable (permission / browser)');
      if (!_alive(t)) return;
      if (_autoListening) {
        // Started by itself: no error screen, just the idle home screen (mic button + text box).
        _autoListening = false;
        state = SaathiState.home;
        _notify();
        return;
      }
      state = SaathiState.error;
      errorText = StringsHi.error.micUnavailable;
      _notify();
      _say(errorText);
    }
  }

  Future<void> onMic({String? samplePhrase}) async {
    _autoListening = false;
    final isFollowUp = state == SaathiState.askAgain;
    final t = _cancel();
    state = isFollowUp ? SaathiState.askAgain : SaathiState.listening;
    transcript = '';
    splashLockedByDebug = false;
    _notify();
    await voice.speak(isFollowUp ? askAgainPrompt : StringsHi.listening.speechPrompt);
    if (!_alive(t)) return;
    await _startListening(
      t,
      samplePhrase ?? (isFollowUp ? SimulatedPhrases.followUp() : SimulatedPhrases.next()),
    );
  }

  Future<void> onExampleChipTap(String chipText) async {
    final t = _cancel();
    await voice.speak(StringsHi.home.speakExamplePrefix(chipText));
    if (!_alive(t)) return;
    await onMic(samplePhrase: chipText);
  }

  // ---- voice questions for the setup forms (name, age, contacts) ---------------------------

  /// What Saathi is asking on a setup screen right now (null = not asking).
  String? voiceFormPrompt;
  Completer<String?>? _voiceAsk;

  /// True when the setup screens may fill themselves by voice.
  bool get voiceFormAvailable => !VoiceService.simulate;

  void _endVoiceAsk(String? answer) {
    final c = _voiceAsk;
    _voiceAsk = null;
    if (c != null && !c.isCompleted) c.complete(answer);
  }

  /// Say [question], listen once, return what was said ('' = silence).
  /// null = stopped (a tap, another screen) or mic unavailable: the form falls back to typing.
  /// Logs never contain the answer.
  Future<String?> askByVoice(String question) async {
    final t = _cancel();
    final done = Completer<String?>();
    _voiceAsk = done;
    voiceFormPrompt = question;
    transcript = '';
    _notify();
    await voice.speak(question);
    if (!_alive(t)) return done.future;
    try {
      final handle = await voice.listen(
        simulatedPhrase: '',
        onPartial: (partial) {
          if (!_alive(t)) return;
          transcript = partial;
          _notify();
        },
        onFinal: (text) {
          _listen = null;
          if (!_alive(t)) return;
          _log('setup: answer received (chars=${text.trim().length})');
          _endVoiceAsk(text.trim());
        },
      );
      if (_alive(t)) {
        _listen = handle;
      } else {
        handle.stop();
      }
    } on VoiceUnavailable {
      _log('setup: mic unavailable, typing only');
      _endVoiceAsk(null);
    }
    return done.future;
  }

  /// Name + phone from one spoken answer ("Rahul, 98765 43210"). Numbers said in words
  /// ("nau aath saat...") are handed to the hosted /contact/parse as a fallback.
  Future<({String? name, String? phone})> parseContactSpeech(String text) async {
    var name = VoiceForm.cleanName(text);
    var phone = VoiceForm.parsePhone(text);
    final api = this.api;
    if (phone == null && api is HttpSaathiApi) {
      final parsed = await api.parseContact(text);
      if (parsed != null && parsed.phoneE164 != null) {
        phone = parsed.phoneE164;
        name ??= parsed.name;
      }
    }
    return (name: name, phone: phone);
  }

  /// Say something on a setup screen without listening.
  Future<void> sayOnForm(String line) async {
    _cancel();
    voiceFormPrompt = line;
    _notify();
    await voice.speak(line);
  }

  /// Stop the voice questions (the elder started typing, or pressed a button).
  void stopVoiceForm() {
    if (voiceFormPrompt == null && _voiceAsk == null) return;
    _cancel();
    voiceFormPrompt = null;
    transcript = '';
    _notify();
  }

  void saveProfileDetails({required String name, required int age, required String language}) {
    setupName = name.trim();
    setupAge = age;
    setupLanguage = language;
    stopVoiceForm();
    state = SaathiState.setupContacts;
    _notify();
  }

  Future<void> saveContacts(List<LocalContact> savedContacts) async {
    final next = SaathiProfile(
      name: setupName,
      age: setupAge,
      language: setupLanguage,
      contacts: List.unmodifiable(savedContacts),
    );
    await profileStore.save(next);
    profile = next;
    voiceFormPrompt = null;
    home();
  }

  void onConfirm(ConfirmAnswer answer) {
    // A tap (or a spoken answer) ends the confirmation listening.
    _listen?.stop();
    _listen = null;
    switch (answer) {
      case ConfirmAnswer.yes:
        if (confirmAction == ConfirmAction.link) {
          unawaited(_openConfirmedLink());   // runs inside the tap, so the browser allows the new tab
          return;
        }
        final contact = confirmContact;
        if (contact == null) {
          state = SaathiState.error;
          errorText = StringsHi.error.speechText;
          _notify();
          return;
        }
        _cancel();
        if (kIsWeb) {
          if (confirmAction == ConfirmAction.message) {
            _startGuidedMessages();
          } else {
            demoCallStarted = false;
            demoCallEnded = false;
            state = SaathiState.demoDialer;
            _guide(StringsHi.demo.callButton, StringsHi.guide.callStep);
          }
          return;
        }
        unawaited(_launchNativeAction(contact));
      case ConfirmAnswer.edit:
        unawaited(onMic());
      case ConfirmAnswer.no:
        home();
    }
  }

  Future<void> _launchNativeAction(LocalContact contact) async {
    final opened = confirmAction == ConfirmAction.message
        ? await ActionLauncher.openMessageDraft(contact, confirmMessage)
        : await ActionLauncher.openDialer(contact);
    if (_disposed) return;
    if (!opened) {
      state = SaathiState.error;
      errorText = StringsHi.error.appUnavailable;
      _notify();
      _say(errorText);
      return;
    }
    state = SaathiState.teachCard;
    lessonReturnedFromApp = true;
    _notify();
    _say(confirmAction == ConfirmAction.message
        ? StringsHi.teachCard.afterMessageSpeech
        : StringsHi.teachCard.afterCallSpeech);
  }

  Future<void> _openConfirmedLink() async {
    final link = confirmLink;
    if (link == null) {
      home();
      return;
    }
    final opened = await LinkLauncher.open(link);
    if (_disposed) return;
    if (!opened) {
      state = SaathiState.error;
      errorText = StringsHi.error.appUnavailable;
      _notify();
      _say(errorText);
      return;
    }
    final speech = StringsHi.confirm.linkOpenedSpeech(confirmLinkKind);
    home(listen: false);   // YouTube / Maps is playing in the other tab: don't listen to it
    _say(speech);
  }

  /// "Video dekhiye" on a lesson from /api/ask (called from a tap).
  Future<void> openLessonVideo() async {
    final url = lessonVideoUrl;
    if (url == null) return;
    await LinkLauncher.open(Uri.parse(url));
  }

  // ---- accessibility guide in the demo apps (web) ---------------------------------------

  void _startGuidedMessages() {
    demoSentMessage = null;
    state = SaathiState.demoMessages;
    _guide(StringsHi.demo.sendButton, StringsHi.guide.sendStep);
  }

  /// Highlight the button named [target] and say [line].
  void _guide(String? target, String line) {
    guideTarget = target;
    _log('guide: highlight "${target ?? '-'}"');
    _notify();
    _say(line);
  }

  void demoMessageSent(String message) {
    demoSentMessage = message;
    _guide(StringsHi.demo.backToSaathi, StringsHi.guide.sentStep);
  }

  /// Back from the demo app: praise what the elder did alone, then the home screen.
  void returnFromDemo() {
    final praise = demoSentMessage != null
        ? StringsHi.guide.praiseMessage
        : (demoCallStarted ? StringsHi.guide.praiseCall : null);
    guideTarget = null;
    home(say: praise == null ? null : '$praise $greeting');
  }

  void demoCallPressed() {
    demoCallStarted = true;
    _guide(StringsHi.demo.endCallButton, StringsHi.guide.callOnStep);
  }

  void demoCallEnd() {
    demoCallEnded = true;
    _guide(StringsHi.demo.backToSaathi, StringsHi.guide.callEndedStep);
  }

  void next() {
    final nextIndex = lessonStepIndex + 1;
    if (nextIndex < lessonSteps.length) {
      state = SaathiState.lessonStep;
      lessonStepIndex = nextIndex;
      _notify();
      _speakLessonLine(lessonSteps[nextIndex].instruction);
    } else if (_apiLessonSteps != null) {
      // Lessons from /api/ask (phone settings, app how-tos) have no "now try it in Messages".
      home(say: '${StringsHi.lesson.apiDoneSpeech} $greeting');
    } else {
      state = SaathiState.lessonDone;
      lessonReturnedFromApp = false;
      _notify();
      _speakLessonLine(StringsHi.lessonDone.speechText);
    }
  }

  void repeatStep() {
    final index = lessonStepIndex.clamp(0, lessonSteps.length - 1);
    _speakLessonLine(lessonSteps[index].instruction);
  }

  void previousStep() {
    if (lessonStepIndex > 0) lessonStepIndex--;
    _notify();
    _speakLessonLine(lessonSteps[lessonStepIndex].instruction);
  }

  // ---- lessons by voice ("aage" / "phir se" / "peeche" / "bas") as well as by the buttons ----

  int _lessonMisses = 0;
  bool get _inLesson => state == SaathiState.lessonStep || state == SaathiState.lessonDone;

  /// Say a lesson line, then listen for the next command (no tap needed).
  void _speakLessonLine(String line, {bool retry = false}) {
    final t = _cancel();
    if (!retry) _lessonMisses = 0;
    unawaited(_sayThenListenLesson(t, line));
  }

  Future<void> _sayThenListenLesson(int t, String line) async {
    await voice.speak(line);
    // Simulated voice would answer "aage" forever: buttons only there.
    if (!_alive(t) || !_inLesson || VoiceService.simulate) return;
    try {
      final handle = await voice.listen(
        simulatedPhrase: 'aage',
        onPartial: (partial) {
          if (!_alive(t)) return;
          transcript = partial;
          _notify();
        },
        onFinal: (text) {
          _listen = null;
          if (!_alive(t) || !_inLesson) return;
          _handleLessonSpeech(text);
        },
      );
      if (_alive(t) && _inLesson) {
        _listen = handle;
      } else {
        handle.stop();
      }
    } on VoiceUnavailable {
      _log('lesson: mic unavailable, buttons only');
    }
  }

  void _handleLessonSpeech(String text) {
    final cmd = parseLessonCommand(text);
    _log('lesson: heard ${cmd?.name ?? 'nothing usable'} (chars=${text.length})');
    if (cmd == LessonCommand.stop) {
      _stopByVoice();
      return;
    }
    if (state == SaathiState.lessonDone) {
      switch (cmd) {
        case LessonCommand.next:
          lessonReturnedFromApp ? confirmLessonOutcome(true) : openMessagesFromLesson();
          return;
        case LessonCommand.repeat || LessonCommand.no || LessonCommand.back:
          confirmLessonOutcome(false); // start the lesson again
          return;
        default:
          break;
      }
    } else {
      switch (cmd) {
        case LessonCommand.next:
          next();
          return;
        case LessonCommand.repeat:
          repeatStep();
          return;
        case LessonCommand.back:
          previousStep();
          return;
        case LessonCommand.video when lessonVideoUrl != null:
          // Web may block a tab opened without a tap: try, and say to tap if it did not open.
          unawaited(openLessonVideo());
          _say(StringsHi.lesson.videoTapHint);
          return;
        default:
          break;
      }
    }
    if (text.trim().isEmpty) return; // silence: wait for the buttons
    if (_lessonMisses < 1) {
      _lessonMisses++;
      _speakLessonLine(StringsHi.lesson.voiceRetry, retry: true);
    }
  }

  /// "aage/agla/fir/ho gaya/haan" -> next, "phir se/dobara/samjha nahi" -> repeat,
  /// "peeche" -> back, "video" -> video, "bas/band/ruko" -> stop, "nahi" -> no.
  /// Devanagari works too. Order matters: "phir se" is repeat, "fir" alone is next.
  static LessonCommand? parseLessonCommand(String text) {
    final words = ContactMatcher.toRoman(text)
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return null;
    final set = words.toSet();
    final joined = ' ${words.join(' ')} ';
    bool has(Set<String> s) => set.any(s.contains);
    const stop = {'bas', 'band', 'ruko', 'ruk', 'chhodo', 'chodo', 'khatam', 'stop', 'rehne', 'exit'};
    const repeat = {'dobara', 'dubara', 'doobara', 'repeat', 'samjha', 'samjhi', 'samajh', 'dohrao', 'dohraiye'};
    const no = {'nahi', 'nahin', 'nai', 'na', 'naa', 'mat', 'no'};
    const back = {'peeche', 'piche', 'pichhe', 'peechhe', 'pichla', 'pichhla', 'pichle', 'back', 'previous'};
    const video = {'video', 'vidio', 'vedio', 'videyo'};
    const next = {
      'aage', 'age', 'aagey', 'agla', 'agle', 'agli', 'next', 'fir', 'phir', 'haan', 'han', 'ha',
      'haa', 'ji', 'theek', 'thik', 'ok', 'okay', 'hogaya', 'chalo', 'yes', 'kholo', 'aur',
    };
    if (has(stop)) return LessonCommand.stop;
    if (has(repeat) || joined.contains(' phir se ') || joined.contains(' fir se ')) return LessonCommand.repeat;
    if (has(no)) return LessonCommand.no;
    if (has(back)) return LessonCommand.back;
    if (has(video)) return LessonCommand.video;
    if (has(next) || joined.contains(' ho gaya ') || joined.contains(' ho gya ')) return LessonCommand.next;
    return null;
  }

  /// [listen]: false when another app/tab was just opened (the mic would hear it).
  /// [say]: spoken instead of the plain greeting (e.g. praise after a guided task).
  /// [quiet]: say [say], then only wait quietly for "Saathi" / "haan" / a command (after "ruko").
  void home({bool listen = true, String? say, bool quiet = false}) {
    final t = _cancel();
    _autoListening = false;
    _readyRounds = 0;
    guideTarget = null;
    demoSentMessage = null;
    demoCallStarted = false;
    demoCallEnded = false;
    state = profile == null ? SaathiState.setupProfile : SaathiState.home;
    transcript = '';
    lessonStepIndex = 0;
    lessonReturnedFromApp = false;
    _apiLessonSteps = null;
    lessonTitle = null;
    lessonVideoUrl = null;
    confirmLink = null;
    confirmLinkKind = '';
    splashLockedByDebug = false;
    errorText = StringsHi.error.speechText;
    _pendingCommand = '';
    _pendingContact = null;
    _pendingIntent = null;
    contactChoices = [];
    _notify();
    if (state != SaathiState.home) return;
    if (quiet) {
      unawaited(_sayThenWait(t, say ?? StringsHi.home.stopped));
    } else if (listen) {
      unawaited(_greetThenListen(t, say));
    } else {
      _say(say ?? greeting);
    }
  }

  /// Home screen: say the greeting, then listen without waiting for a tap.
  Future<void> _greetThenListen(int t, [String? line]) async {
    await voice.speak(line ?? greeting);
    if (!Round2Config.handsFree || VoiceService.simulate) return;
    if (!_alive(t) || state != SaathiState.home) return;
    _log('home: listening automatically');
    _autoListening = true;
    state = SaathiState.listening;
    transcript = '';
    _notify();
    await _startListening(t, SimulatedPhrases.next());
  }

  // ---- hands-free loop on the home screen ------------------------------------------------

  /// Listen quietly on the home screen. [ask]: say "kuch poochna hai?" first (only the first
  /// time after a silence, so Saathi does not nag every few seconds).
  Future<void> _waitForReady(int t, {bool ask = false}) async {
    if (!_alive(t) || state != SaathiState.home) return;
    if (_readyRounds >= _maxReadyRounds) {
      _log('home: long silence, stopped listening (mic button)');
      homeWaiting = false;
      _notify();
      return;
    }
    _readyRounds++;
    homeWaiting = true;
    _notify();
    if (ask) await voice.speak(StringsHi.home.readyQuestion);
    if (!_alive(t) || state != SaathiState.home) return;
    try {
      final handle = await voice.listen(
        simulatedPhrase: 'haan',
        onPartial: (_) {},
        onFinal: (text) {
          _listen = null;
          if (!_alive(t) || state != SaathiState.home) return;
          _handleReadySpeech(t, text);
        },
      );
      if (_alive(t) && state == SaathiState.home) {
        _listen = handle;
      } else {
        handle.stop();
      }
    } on VoiceUnavailable {
      _log('home: mic unavailable, waiting for the mic button');
      homeWaiting = false;
      _notify();
    }
  }

  void _handleReadySpeech(int t, String text) {
    final said = text.trim();
    final answer = parseReadyAnswer(said);
    _log('home: heard ${answer.name} (chars=${said.length})');
    switch (answer) {
      case ReadyAnswer.yes:
        unawaited(_listenForCommand());
      case ReadyAnswer.command:
        _readyRounds = 0;
        homeWaiting = false;
        unawaited(processUserQuery(said));
      case ReadyAnswer.no:
        homeWaiting = false;
        _notify();
        _say(StringsHi.home.noThanks);
      case ReadyAnswer.unclear:
        unawaited(_waitForReady(t)); // silence or one stray word: keep listening quietly
    }
  }

  /// "Haan" on the home screen: the listening screen, hands-free (silence loops back home).
  Future<void> _listenForCommand() async {
    final t = _cancel();
    _autoListening = true;
    state = SaathiState.listening;
    transcript = '';
    _notify();
    await voice.speak(StringsHi.listening.speechPrompt);
    if (!_alive(t)) return;
    await _startListening(t, SimulatedPhrases.next());
  }

  Future<void> _sayThenWait(int t, String line) async {
    await voice.speak(line);
    if (!Round2Config.handsFree || VoiceService.simulate) return;
    if (!_alive(t) || state != SaathiState.home) return;
    await _waitForReady(t);
  }

  /// "ruko" / "bas" / "band karo" / "rehne do" / "wapas jao": stop what Saathi is doing and go
  /// back to the home screen, which then only listens quietly for "Saathi" (no greeting loop).
  void _stopByVoice() {
    _pendingCommand = '';
    _pendingContact = null;
    _pendingIntent = null;
    home(quiet: true);
  }

  /// True when the WHOLE answer is a stop command ("ruko", "bas", "band karo", "rehne do",
  /// "wapas jao", "रुको"). "bas pahunch raha hoon" is a message, not a stop.
  static bool isStopCommand(String text) {
    final words = ContactMatcher.toRoman(text)
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty || words.length > 5) return false;
    const stop = {
      'ruko', 'ruk', 'ruka', 'rukiye', 'rukie', 'rukjao', 'bas', 'band', 'stop', 'cancel', 'chhodo',
      'chodo', 'chhod', 'rehne', 'rahne', 'wapas', 'vapas', 'peeche', 'piche', 'pichhe', 'khatam', 'hatao',
    };
    const glue = {
      'karo', 'kar', 'kariye', 'kijiye', 'karein', 'do', 'dijiye', 'jao', 'jaiye', 'jaao', 'chalo', 'ji',
      'abhi', 'please', 'saathi', 'sathi', 'yahin', 'ho', 'gaya', 'ek', 'minute', 'zara', 'jara', 'hai',
    };
    return words.any(stop.contains) && words.every((w) => stop.contains(w) || glue.contains(w));
  }

  /// Contacts screen -> back to the profile screen (voice "peeche" / the back button).
  void backToProfileSetup() {
    stopVoiceForm();
    state = SaathiState.setupProfile;
    _notify();
  }

  /// Short "haan / taiyaar hoon / Saathi" -> yes, short "nahi / baad mein" -> no,
  /// anything longer -> treat it as the command itself, one stray word / silence -> unclear.
  static ReadyAnswer parseReadyAnswer(String text) {
    final words = ContactMatcher.toRoman(text)
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return ReadyAnswer.unclear;
    if (isStopCommand(text)) return ReadyAnswer.no;
    bool has(Set<String> s) => words.any(s.contains);
    const ready = {'taiyar', 'taiyaar', 'tayar', 'tayyar', 'taiyyar', 'ready'};
    const yes = {
      'haan', 'han', 'ha', 'haa', 'hanji', 'ji', 'jee', 'yes', 'ok', 'okay', 'theek', 'thik',
      'bilkul', 'zaroor', 'jaroor', 'saathi', 'sathi', 'suno', 'suniye', ...ready,
    };
    // No bare "na": "Ramesh ko phone karo na" is a command, not a no.
    const no = {'nahi', 'nahin', 'nai', 'no', 'mat', 'baad', 'rehne'};
    if (words.length <= 4 && has(no) && !has(ready)) return ReadyAnswer.no;
    if (has(ready) || (words.length <= 3 && has(yes))) return ReadyAnswer.yes;
    if (words.length >= 2) return ReadyAnswer.command;
    return ReadyAnswer.unclear;
  }

  void submitText(String text) => unawaited(processUserQuery(text));

  void finishTeachCard() => home();

  void openMessagesFromLesson() {
    final contact = contacts.firstWhereOrNull((item) => item.role != 'authoritative') ?? contacts.firstOrNull;
    if (contact == null) {
      home();
      return;
    }
    confirmContact = contact;
    confirmMessage = 'Namaste, main aapse baat karna chahta hoon.';
    if (kIsWeb) {
      _startGuidedMessages();
    } else {
      unawaited(_launchNativeAction(contact));
    }
  }

  void confirmLessonOutcome(bool completed) {
    if (completed) {
      home();
      return;
    }
    _cancel();
    state = SaathiState.lessonStep;
    lessonStepIndex = 0;
    lessonReturnedFromApp = false;
    _notify();
    _speakLessonLine(lessonSteps.first.instruction);
  }

  Future<void> startAskAgain(String prompt, {String needs = 'contact', String? command}) async {
    if (command != null && command.isNotEmpty) _pendingCommand = command;
    askAgainPrompt = prompt;
    askAgainNeed = needs;
    final t = _cancel();
    state = SaathiState.askAgain;
    transcript = '';
    _notify();
    await voice.speak(prompt);
    if (!_alive(t)) return;
    await _startListening(t, SimulatedPhrases.followUp());
  }

  Future<void> chooseContact(LocalContact contact) async {
    final command = _pendingCommand;
    _pendingCommand = '';
    contactChoices = [];
    await _submitToApi(command, contact);
  }

  Future<void> processUserQuery(String rawQuery) async {
    final incoming = rawQuery.trim();
    _log('query: received (chars=${incoming.length}, devanagari=${RegExp(r'[\u0900-\u097F]').hasMatch(incoming)}, '
        'pending=${_pendingCommand.isNotEmpty}, state=${state.name})');
    if (incoming.isEmpty && _autoListening) {
      // Listening started by itself and the elder said nothing: back to the home screen,
      // ask once "kuch poochna hai?", then keep listening quietly (loop).
      _autoListening = false;
      final t = _cancel();
      state = SaathiState.home;
      transcript = '';
      _notify();
      final firstTime = _readyRounds == 0;
      _log('home: nothing said, waiting for "haan" / a command (round $_readyRounds)');
      unawaited(_waitForReady(t, ask: firstTime));
      return;
    }
    if (incoming.isNotEmpty) _readyRounds = 0;
    _autoListening = false;
    if (incoming.isEmpty) {
      // Nothing heard while answering a follow-up question: ask once more before giving up.
      if (_pendingCommand.isNotEmpty && _emptyRetries < 1) {
        _emptyRetries++;
        _log('query: empty answer to a follow-up, asking again');
        await startAskAgain(askAgainPrompt, needs: askAgainNeed, command: _pendingCommand);
        return;
      }
      _emptyRetries = 0;
      state = SaathiState.notUnderstood;
      _notify();
      _say(StringsHi.notUnderstood.speechText);
      return;
    }

    _emptyRetries = 0;
    if (isStopCommand(incoming)) {
      _log('voice: stop command');
      _stopByVoice();
      return;
    }
    String command = incoming;
    LocalContact? forcedContact = _pendingContact;
    if (_pendingCommand.isNotEmpty) {
      command = _pendingCommand;
      if (askAgainNeed == 'contact') {
        final match = contactMatcher.match(incoming, contacts);
        if (match.contacts.isEmpty) {
          // Answered "kisko?" with a name that is not saved.
          _log('query: follow-up name not in saved contacts');
          _pendingCommand = '';
          _showContactNotSaved(null);
          return;
        }
        if (match.ambiguous) {
          contactChoices = match.contacts;
          await startAskAgain('Aap kis se baat karna chahte hain?', needs: 'contact', command: command);
          return;
        }
        forcedContact = match.unique;
      } else if (await _answerFollowUp(incoming)) {
        return;
      } else {
        command = '$command $incoming';
      }
    }
    _pendingCommand = '';
    _pendingContact = null;
    _pendingIntent = null;
    contactChoices = [];
    await _submitToApi(command, forcedContact);
  }

  Future<void> _submitToApi(String command, LocalContact? forcedContact) async {
    final match = forcedContact == null
        ? contactMatcher.match(command, contacts)
        // Contact chosen in a follow-up: still find its words in the sentence, if any.
        : ContactMatch([forcedContact], contactMatcher.match(command, [forcedContact]).phrases);
    if (match.ambiguous) {
      _pendingCommand = command;
      askAgainNeed = 'contact';
      askAgainPrompt = 'Aap kis se baat karna chahte hain?';
      contactChoices = match.contacts;
      await startAskAgain(askAgainPrompt, needs: 'contact', command: command);
      return;
    }

    _log('query: contact match = ${match.unique?.id ?? (match.ambiguous ? 'ambiguous' : 'none')}');
    final t = _cancel();
    state = SaathiState.thinking;
    transcript = command;
    _notify();
    _say(StringsHi.thinking.speechText);
    final result = await api.understand(
      command,
      matchedContact: match.unique,
      contactPhrase: match.unique == null ? null : match.phraseFor(match.unique!),
      language: language,
      platform: kIsWeb ? 'web' : 'android',
    );
    _log('api: result = ${result.runtimeType} (alive=${_alive(t)})');
    if (!_alive(t)) return;

    switch (result) {
      case SendMessageConfirm(:final contact, :final message):
        confirmAction = ConfirmAction.message;
        confirmContact = contact;
        confirmMessage = message;
        confirmQuery = message;
        state = SaathiState.confirm;
        _notify();
        unawaited(_askConfirmByVoice(t, StringsHi.confirm.messageQuestion(contact.name, message)));
      case CallConfirm(:final contact):
        confirmAction = ConfirmAction.call;
        confirmContact = contact;
        confirmMessage = '';
        confirmQuery = contact.name;
        state = SaathiState.confirm;
        _notify();
        unawaited(_askConfirmByVoice(t, StringsHi.confirm.callQuestion(contact.name)));
      case TeachLesson(:final lesson):
        _apiLessonSteps = null;
        lessonTitle = null;
        lessonVideoUrl = null;
        state = SaathiState.lessonStep;
        lessonStepIndex = 0;
        lessonReturnedFromApp = false;
        _notify();
        _speakLessonLine(lesson == 'call' ? StringsHi.lesson.callIntro : lessonSteps.first.instruction);
      case ApiLesson(:final kind, :final title, :final steps, :final videoUrl):
        _startApiLesson(kind: kind, title: title, steps: steps, videoUrl: videoUrl);
      case OpenLinkConfirm(:final kind, :final query, :final url):
        confirmAction = ConfirmAction.link;
        confirmContact = null;
        confirmMessage = '';
        confirmLink = url;
        confirmLinkKind = kind;
        confirmQuery = query;
        state = SaathiState.confirm;
        _notify();
        unawaited(_askConfirmByVoice(t, StringsHi.confirm.linkQuestion(kind, query)));
      case MoneyBlocked():
        state = SaathiState.moneyBlocked;
        _notify();
        _say(StringsHi.moneyBlocked.speechText);
      case ContactNotSaved(:final name):
        _showContactNotSaved(name);
      case AskAgain(:final prompt, :final needs, :final intent):
        _pendingIntent = intent;
        if (needs == 'message') _pendingContact = match.unique;
        await startAskAgain(prompt, needs: needs ?? 'contact', command: command);
      case NotUnderstood():
        state = SaathiState.notUnderstood;
        _notify();
        _say(StringsHi.notUnderstood.speechText);
      case ServerError():
        state = SaathiState.error;
        errorText = StringsHi.error.speechText;
        _notify();
        _say(errorText);
    }
  }

  /// Answer to "Kya sandesh bhejna hai?" or "Kya chalana hai?": we already know the action and
  /// the contact, so the answer IS the message / the search text. It still goes to the backend
  /// alone, only so the money guard can block e.g. "5000 rupaye bhej do".
  /// Returns false when this follow-up is not one of those (caller falls back).
  Future<bool> _answerFollowUp(String answer) async {
    final intent = _pendingIntent;
    final contact = _pendingContact;
    final isMessage = askAgainNeed == 'message' && intent == 'message' && contact != null;
    final isQuery = askAgainNeed == 'query' && const {'youtube', 'search', 'maps'}.contains(intent);
    if (!isMessage && !isQuery) return false;

    _pendingCommand = '';
    _pendingContact = null;
    _pendingIntent = null;
    final t = _cancel();
    state = SaathiState.thinking;
    transcript = answer;
    _notify();
    final check = await api.understand(answer, language: language, platform: kIsWeb ? 'web' : 'android');
    if (!_alive(t)) return true;
    if (check is MoneyBlocked) {
      _log('follow-up: money guard blocked the answer');
      state = SaathiState.moneyBlocked;
      _notify();
      _say(StringsHi.moneyBlocked.speechText);
      return true;
    }
    _log('follow-up: answer used directly as the ${isMessage ? 'message' : '$intent query'}');
    if (isMessage) {
      final to = contact;
      confirmAction = ConfirmAction.message;
      confirmContact = to;
      confirmMessage = answer;
      confirmQuery = answer;
      state = SaathiState.confirm;
      _notify();
      unawaited(_askConfirmByVoice(t, StringsHi.confirm.messageQuestion(to.name, answer)));
    } else {
      final kind = intent!;
      confirmAction = ConfirmAction.link;
      confirmContact = null;
      confirmMessage = '';
      confirmLinkKind = kind;
      confirmQuery = answer;
      confirmLink = HttpSaathiApi.linkFor(kind, answer, null);
      state = SaathiState.confirm;
      _notify();
      unawaited(_askConfirmByVoice(t, StringsHi.confirm.linkQuestion(kind, answer)));
    }
    return true;
  }

  // ---- confirm by voice ("haan" / "nahi" / "badlo") as well as by the buttons ----------

  Future<void> _askConfirmByVoice(int t, String question, {bool retry = false}) async {
    if (!retry) _confirmRetries = 0;
    await voice.speak(question);
    if (!_alive(t) || state != SaathiState.confirm) return;
    try {
      final handle = await voice.listen(
        simulatedPhrase: 'haan',
        onPartial: (partial) {
          if (!_alive(t)) return;
          transcript = partial;
          _notify();
        },
        onFinal: (text) {
          _listen = null;
          if (!_alive(t) || state != SaathiState.confirm) return;
          _handleConfirmSpeech(t, text);
        },
      );
      if (_alive(t) && state == SaathiState.confirm) {
        _listen = handle;
      } else {
        handle.stop();
      }
    } on VoiceUnavailable {
      _log('confirm: mic unavailable, buttons only');
    }
  }

  void _handleConfirmSpeech(int t, String text) {
    if (isStopCommand(text)) {
      _log('confirm: stop command');
      _stopByVoice();
      return;
    }
    final answer = parseConfirmAnswer(text);
    _log('confirm: heard ${answer?.name ?? 'nothing usable'} (chars=${text.length})');
    if (answer == null) {
      if (_confirmRetries < 1) {
        _confirmRetries++;
        unawaited(_askConfirmByVoice(t, StringsHi.confirm.sayYesNo, retry: true));
      }
      return; // after one retry: wait for the buttons
    }
    if (answer == ConfirmAnswer.yes && confirmAction == ConfirmAction.link && kIsWeb) {
      // Chrome opens a new tab from a spoken "haan" only if pop-ups are allowed for this site;
      // otherwise it silently blocks it (and the app cannot tell). So: try, and keep the
      // confirm screen with "if it did not open, tap Haan".
      final link = confirmLink;
      if (link != null) unawaited(LinkLauncher.open(link));
      _log('confirm: voice yes on web -> tried to open the link (may be blocked as a pop-up)');
      _say(StringsHi.confirm.tapToOpen(confirmLinkKind));
      return;
    }
    onConfirm(answer);
  }

  /// "haan" / "ji" / "theek hai" / "bhej do" -> yes, "nahi" / "mat" -> no, "badlo" -> edit.
  /// Devanagari ("हाँ", "नहीं", "बदलो") works too. "No" words are checked first, so
  /// "mat karo" is never read as yes.
  static ConfirmAnswer? parseConfirmAnswer(String text) {
    final words = ContactMatcher.toRoman(text)
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.isNotEmpty)
        .toSet();
    if (words.isEmpty) return null;
    const no = {'nahi', 'nahin', 'nai', 'na', 'naa', 'mat', 'no', 'nope', 'cancel', 'rehne', 'ruko', 'galat'};
    const edit = {'badlo', 'badalo', 'badal', 'dobara', 'phir', 'fir', 'change', 'edit'};
    const yes = {
      'haan', 'han', 'ha', 'haa', 'hanji', 'ji', 'jee', 'theek', 'thik', 'ok', 'okay', 'yes',
      'bhejo', 'bhej', 'kar', 'karo', 'chalao', 'kholo', 'lagao', 'sahi', 'bilkul', 'zaroor', 'jaroor',
    };
    if (words.any(no.contains)) return ConfirmAnswer.no;
    if (words.any(edit.contains)) return ConfirmAnswer.edit;
    if (words.any(yes.contains)) return ConfirmAnswer.yes;
    return null;
  }

  void _showContactNotSaved(String? name) {
    _cancel();
    state = SaathiState.error;
    errorText = name == null ? StringsHi.error.contactNotSavedGeneric : StringsHi.error.contactNotSaved(name);
    _notify();
    _say(errorText);
  }

  void _startApiLesson({
    required String kind,
    required String title,
    required List<String> steps,
    required String? videoUrl,
  }) {
    final texts = [
      ...steps,
      // Web cannot open Android settings: remind where to do it.
      if (kind == 'phone_setting' && kIsWeb) StringsHi.lesson.phoneSettingWebNote,
      if (steps.isEmpty && videoUrl != null) StringsHi.lesson.videoOnlySpeech,
    ];
    // Never an empty lesson (e.g. phone setting with AI off on Android).
    if (texts.isEmpty) texts.add(StringsHi.lesson.phoneSettingWebNote);
    _apiLessonSteps = [
      for (var i = 0; i < texts.length; i++)
        LessonStepCopy(
          stepNumber: i + 1,
          instruction: texts[i],
          screenTarget: ScreenTarget.icon,
          semanticsLabel: texts[i],
          showMockup: false,
        ),
    ];
    lessonTitle = title;
    lessonVideoUrl = videoUrl;
    lessonStepIndex = 0;
    lessonReturnedFromApp = false;
    state = SaathiState.lessonStep;
    _notify();
    _speakLessonLine('$title. ${texts.first}');
  }

  void setDebugState(SaathiState target, {int? lessonStep, bool? returned}) {
    _cancel();
    state = target;
    transcript = target == SaathiState.listening ? 'Priya ko bolo ki...' : '';
    lessonStepIndex = lessonStep ?? (target == SaathiState.lessonStep ? 0 : 0);
    lessonReturnedFromApp = returned ?? false;
    splashLockedByDebug = target == SaathiState.splash;
    _notify();
  }

  @override
  void dispose() {
    _cancel();
    _disposed = true;
    super.dispose();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
  T? firstWhereOrNull(bool Function(T) test) {
    for (final item in this) {
      if (test(item)) return item;
    }
    return null;
  }
}
