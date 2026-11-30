/// Every user-facing Hinglish line in one place (ported from strings_hi.ts).
/// Screens still speak sensible lines even when the backend is down.
library;

enum ScreenTarget { icon, newChat, contact, input, send }

class LessonStepCopy {
  const LessonStepCopy({
    required this.stepNumber,
    required this.instruction,
    required this.screenTarget,
    required this.semanticsLabel,
    this.showMockup = true,
  });
  final int stepNumber;
  final String instruction;
  final ScreenTarget screenTarget;
  final String semanticsLabel;

  /// false for lessons from the server: their steps are not about the Messages app,
  /// so the Messages mock-up would mislead.
  final bool showMockup;
}

class StringsHi {
  static const appName = 'Digital Saathi';
  static const tagline = 'Aapka phone saathi';

  static const common = HiCommon();
  static const splash = HiSplash();
  static const setup = HiSetup();
  static const home = HiHome();
  static const listening = HiListening();
  static const thinking = HiThinking();
  static const confirm = HiConfirm();
  static const teachCard = HiTeachCard();
  static const lesson = HiLesson();
  static const lessonDone = HiLessonDone();
  static const moneyBlocked = HiMoneyBlocked();
  static const askAgain = HiAskAgain();
  static const notUnderstood = HiNotUnderstood();
  static const error = HiError();
  static const demo = HiDemo();
  static const debug = HiDebug();
}

class HiCommon {
  const HiCommon();
  final stopButton = 'Ruko';
  final stopSemantics = 'Ruko aur shuru par wapas jayein';
  final saathiAvatarAlt = 'Digital Saathi ka chitra';
  final typeInsteadPlaceholder = 'Yahan likhein, jaise: Kishore Kumar ke gaane...';
  final sendButton = 'Bhejo';
  final closeLabel = 'Band karein';
  final cancelLabel = 'Wapas jayein';
}

class HiSplash {
  const HiSplash();
  final semanticsLabel = 'Digital Saathi shuru ho raha hai, Aapka phone saathi';
  final skipButton = 'Shuru karein';
}

class HiSetup {
  const HiSetup();
  final title = 'Aapke baare mein';
  final namePrompt = 'Aapka naam kya hai?';
  final agePrompt = 'Aapki umar kitni hai?';
  final contactTitle = 'Parivar ka contact jodiye';
  final contactName = 'Naam';
  final relation = 'Rishta';
  final phone = 'Mobile number';
  final authoritative = 'Paise ke faisle lene wale';
  final family = 'Parivar ka sadasya';
  final addContact = 'Aur contact jodiye';
  final continueButton = 'Aage';
  final startButton = 'Shuru karein';
  final validation = 'Naam, rishta aur poora phone number bhariye.';
}

class HiHome {
  const HiHome();
  final greeting = 'Namaste! Aaj main aapki kya madad karun?';
  final micLabel = 'Boliye';
  final micSemantics = 'Boliye button dabakar apni baat kahein';
  final examplesHeading = 'Aise boliye:';
  final exampleOne = 'Meena ko sandesh bhejo';
  final exampleOneQuery = 'Meena ko sandesh bhejo';
  final exampleTwo = 'Ramesh ko phone karo';
  final exampleTwoQuery = 'Ramesh ko phone karo';
  String speakExamplePrefix(String example) => 'Aap aise bol sakte hain: $example';
}

class HiListening {
  const HiListening();
  final speechPrompt = 'Main sun raha hoon, aaram se boliye.';
  final waitingTranscript = 'Sun raha hoon...';
  final micListeningSemantics = 'Saathi aapki awaaz sun raha hai';
}

class HiThinking {
  const HiThinking();
  final speechText = 'Samajh raha hoon…';
  final semanticsLabel = 'Saathi aapki baat samajh raha hai';
}

class HiConfirm {
  const HiConfirm();
  String messageQuestion(String name, String message) => "$name ko yahi sandesh bhejun: $message?";
  String callQuestion(String name) => "$name ko phone karun?";
  final messageLabel = 'Message app mein sandesh';
  final callLabel = 'Phone app mein call';
  final yesButton = 'Haan';
  final editButton = 'Badlo';
  final noButton = 'Nahi';
  String linkQuestion(String kind, String query) => switch (kind) {
        'youtube' => 'YouTube par "$query" chalaun?',
        'maps' => '"$query" ka rasta kholun?',
        _ => 'Google par "$query" dhundun?',
      };
  String linkLabel(String kind) => switch (kind) {
        'youtube' => 'YouTube par chalega',
        'maps' => 'Map mein khulega',
        _ => 'Google par dhundenge',
      };
  String linkOpenedSpeech(String kind) => switch (kind) {
        'youtube' => 'YouTube khul gaya. Jo video chalana hai, us par dabaiye.',
        'maps' => 'Map khul gaya. Rasta dekhne ke liye neela button dabaiye.',
        _ => 'Google khul gaya. Jo jawab chahiye, us par dabaiye.',
      };
  final yesSemantics = 'Haan, aage badhein';
  final editSemantics = 'Badlo, phir se bolein';
  final noSemantics = 'Nahi, wapas Home jayein';
}

class HiTeachCard {
  const HiTeachCard();
  final speechText = 'Ab khule hue phone app mein aakhri button dabaiye.';
  final afterMessageSpeech = 'Sandesh Messages app mein khula hai. Bhejne se pehle dekh lijiye.';
  final afterCallSpeech = 'Phone dialer khula hai. Hara call button dabaiye.';
  final illustrationCaption = 'Messages aur Phone app ka chitra';
  final doneButton = 'Ho gaya';
  final reopenYoutubeButton = 'Messages phir kholo';
  final illustrationAlt = 'Phone app ke aakhri button ka chitra';
}

class HiLesson {
  const HiLesson();
  final callIntro = 'Ab phone app mein number dekhkar call button dabaiye.';
  final totalSteps = 5;
  String stepSemantics(int current, int total) => 'Step $current of $total';
  final nextButton = 'Aage';
  final videoButton = 'Video dekhiye';
  final videoOnlySpeech = 'Iska video hai. Video dekhiye button dabaiye.';
  final phoneSettingWebNote = 'Ye apne phone ki Settings mein kijiye.';
  final repeatButton = 'Phir se batao';
  List<LessonStepCopy> get steps => const [
        LessonStepCopy(
          stepNumber: 1,
          instruction: 'Phone par Messages app kholiye',
          screenTarget: ScreenTarget.icon,
          semanticsLabel: 'Phone screen par Messages app par laal ghera hai',
        ),
        LessonStepCopy(
          stepNumber: 2,
          instruction: 'Naya sandesh likhne wala button dabaiye',
          screenTarget: ScreenTarget.newChat,
          semanticsLabel: 'Naya sandesh button par laal ghera hai',
        ),
        LessonStepCopy(
          stepNumber: 3,
          instruction: 'Jisko sandesh bhejna hai, unka naam chuniye',
          screenTarget: ScreenTarget.contact,
          semanticsLabel: 'Parivar ke sadasya ke naam par laal ghera hai',
        ),
        LessonStepCopy(
          stepNumber: 4,
          instruction: 'Sandesh likhne wale box mein apni baat likhiye',
          screenTarget: ScreenTarget.input,
          semanticsLabel: 'Message likhne wale white box par laal ghera hai',
        ),
        LessonStepCopy(
          stepNumber: 5,
          instruction: 'Sandesh bhejne ke liye Send dabaiye',
          screenTarget: ScreenTarget.send,
          semanticsLabel: 'Sandesh bhejne ke button par laal ghera hai',
        ),
      ];
}

class HiLessonDone {
  const HiLessonDone();
  final speechText = 'Bahut badhiya! Ab Messages app mein khud koshish kijiye.';
  final openMessagesButton = 'Messages kholo';
  final afterReturnSpeech = 'Ho gaya?';
  final afterReturnYes = 'Haan';
  final afterReturnRetry = 'Nahi, phir se sikhao';
  final successBadgeSemantics = 'Seekhne ka kaam poora hua';
}

class HiMoneyBlocked {
  const HiMoneyBlocked();
  final speechText = 'Paise ke kaam mein main madad nahi karta. Yeh kaam family ke saath kijiye.';
  final okButton = 'Theek hai';
  final shieldSemantics = 'Suraksha dhaal: Paise ke kaam ke liye parivar ki madad lein';
}

class HiAskAgain {
  const HiAskAgain();
  final defaultQuestion = 'Kisko sandesh bhejna hai?';
  final listeningHint = 'Sun raha hoon...';
}

class HiNotUnderstood {
  const HiNotUnderstood();
  final speechText = 'Maaf kijiye, phir se boliye. Jaise:';
  final tryAgainButton = 'Boliye';
}

class HiError {
  const HiError();
  final speechText = 'Server se connect nahi ho paya.';
  final micUnavailable = 'Mic nahi chal raha. Neeche likh kar bataiye.';
  final fallbackLabel = 'Yahan likh kar bhej sakte hain:';
  final retryButton = 'Bhejo';
  final tryAgainListeningButton = 'Phir se koshish karein';
  final appUnavailable = 'Phone app nahi khul paya. Dobara koshish karein.';
}

class HiDemo {
  const HiDemo();
  final messagesTitle = 'Demo Messages';
  final dialerTitle = 'Demo Phone';
  final demoLabel = 'Demo phone';
  final sendButton = 'Send';
  final callButton = 'Call';
  final backToSaathi = 'Saathi par wapas';
  final draftHint = 'Sandesh likhein';
  final sentLabel = 'Sandesh bhej diya gaya';
  String calling(String name) => '$name ko call ho raha hai...';
}

class HiDebug {
  const HiDebug();
  final title = 'Preview States (Debug)';
  final subtitle = 'Kisi bhi screen ko dekhne ke liye chuniye';
  final close = 'Band karein';
}
