import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/local_contact.dart';
import '../services/actions.dart';
import '../services/api.dart';
import '../services/contact_matcher.dart';
import '../services/fake_api.dart';
import '../services/profile_store.dart';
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
  String? demoSentMessage;
  String askAgainPrompt = 'Kisko sandesh bhejna hai?';
  String askAgainNeed = 'contact';
  List<LocalContact> contactChoices = [];
  String errorText = StringsHi.error.speechText;
  bool splashLockedByDebug = false;

  String _pendingCommand = '';
  LocalContact? _pendingContact;
  int _token = 0;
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
        if (state == SaathiState.home) _say(greeting);
      }
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  int _cancel() {
    _token++;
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
      if (!_alive(t)) return;
      state = SaathiState.error;
      errorText = StringsHi.error.micUnavailable;
      _notify();
      _say(errorText);
    }
  }

  Future<void> onMic({String? samplePhrase}) async {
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

  void saveProfileDetails({required String name, required int age, required String language}) {
    setupName = name.trim();
    setupAge = age;
    setupLanguage = language;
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
    home();
  }

  void onConfirm(ConfirmAnswer answer) {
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
            demoSentMessage = null;
            state = SaathiState.demoMessages;
          } else {
            demoCallStarted = false;
            state = SaathiState.demoDialer;
          }
          _notify();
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
    home();
    _say(speech);
  }

  /// "Video dekhiye" on a lesson from /api/ask (called from a tap).
  Future<void> openLessonVideo() async {
    final url = lessonVideoUrl;
    if (url == null) return;
    await LinkLauncher.open(Uri.parse(url));
  }

  void demoMessageSent(String message) {
    demoSentMessage = message;
    _notify();
  }

  void returnFromDemo() {
    state = SaathiState.teachCard;
    lessonReturnedFromApp = true;
    _notify();
    _say(confirmAction == ConfirmAction.message
        ? StringsHi.teachCard.afterMessageSpeech
        : StringsHi.teachCard.afterCallSpeech);
  }

  void demoCallPressed() {
    demoCallStarted = true;
    _notify();
    _say(StringsHi.teachCard.afterCallSpeech);
  }

  void next() {
    final nextIndex = lessonStepIndex + 1;
    if (nextIndex < lessonSteps.length) {
      state = SaathiState.lessonStep;
      lessonStepIndex = nextIndex;
      _notify();
      _say(lessonSteps[nextIndex].instruction);
    } else {
      state = SaathiState.lessonDone;
      lessonReturnedFromApp = false;
      _notify();
      _say(StringsHi.lessonDone.speechText);
    }
  }

  void repeatStep() {
    final index = lessonStepIndex.clamp(0, lessonSteps.length - 1);
    _say(lessonSteps[index].instruction);
  }

  void home() {
    _cancel();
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
    contactChoices = [];
    _notify();
    if (state == SaathiState.home) _say(greeting);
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
      demoSentMessage = null;
      state = SaathiState.demoMessages;
      _notify();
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
    _say(lessonSteps.first.instruction);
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
    if (incoming.isEmpty) {
      state = SaathiState.notUnderstood;
      _notify();
      _say(StringsHi.notUnderstood.speechText);
      return;
    }

    String command = incoming;
    LocalContact? forcedContact = _pendingContact;
    if (_pendingCommand.isNotEmpty) {
      command = _pendingCommand;
      if (askAgainNeed == 'contact') {
        final match = contactMatcher.match(incoming, contacts);
        if (match.ambiguous) {
          contactChoices = match.contacts;
          await startAskAgain('Aap kis se baat karna chahte hain?', needs: 'contact', command: command);
          return;
        }
        forcedContact = match.unique;
      } else {
        command = '$command $incoming';
      }
    }
    _pendingCommand = '';
    _pendingContact = null;
    contactChoices = [];
    await _submitToApi(command, forcedContact);
  }

  Future<void> _submitToApi(String command, LocalContact? forcedContact) async {
    final match = forcedContact == null ? contactMatcher.match(command, contacts) : ContactMatch([forcedContact]);
    if (match.ambiguous) {
      _pendingCommand = command;
      askAgainNeed = 'contact';
      askAgainPrompt = 'Aap kis se baat karna chahte hain?';
      contactChoices = match.contacts;
      await startAskAgain(askAgainPrompt, needs: 'contact', command: command);
      return;
    }

    final t = _cancel();
    state = SaathiState.thinking;
    transcript = command;
    _notify();
    _say(StringsHi.thinking.speechText);
    final result = await api.understand(
      command,
      matchedContact: match.unique,
      language: language,
      platform: kIsWeb ? 'web' : 'android',
    );
    if (!_alive(t)) return;

    switch (result) {
      case SendMessageConfirm(:final contact, :final message):
        confirmAction = ConfirmAction.message;
        confirmContact = contact;
        confirmMessage = message;
        confirmQuery = message;
        state = SaathiState.confirm;
        _notify();
        _say(StringsHi.confirm.messageQuestion(contact.name, message));
      case CallConfirm(:final contact):
        confirmAction = ConfirmAction.call;
        confirmContact = contact;
        confirmMessage = '';
        confirmQuery = contact.name;
        state = SaathiState.confirm;
        _notify();
        _say(StringsHi.confirm.callQuestion(contact.name));
      case TeachLesson(:final lesson):
        _apiLessonSteps = null;
        lessonTitle = null;
        lessonVideoUrl = null;
        state = SaathiState.lessonStep;
        lessonStepIndex = 0;
        lessonReturnedFromApp = false;
        _notify();
        _say(lesson == 'call' ? StringsHi.lesson.callIntro : lessonSteps.first.instruction);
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
        _say(StringsHi.confirm.linkQuestion(kind, query));
      case MoneyBlocked():
        state = SaathiState.moneyBlocked;
        _notify();
        _say(StringsHi.moneyBlocked.speechText);
      case AskAgain(:final prompt, :final needs):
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
    _say('$title. ${texts.first}');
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
