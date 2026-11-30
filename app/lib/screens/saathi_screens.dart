import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../controllers/saathi_controller.dart';
import '../config/round2_config.dart';
import '../models/local_contact.dart';
import '../services/contact_matcher.dart';
import '../services/voice_form.dart';
import '../strings_hi.dart';
import '../theme/saathi_theme.dart';
import '../widgets/example_chip.dart';
import '../widgets/loop.dart';
import '../widgets/phone_step_mockup.dart';
import '../widgets/saathi_button.dart';
import '../widgets/saathi_logo.dart';
import '../widgets/speech_card.dart';
import '../widgets/voice_orb.dart';
import 'demo_phone_apps.dart';

/// Picks the screen for the current state, with the calm fade from the design.
class SaathiStateView extends StatelessWidget {
  const SaathiStateView({super.key, required this.c, required this.onLogoLongPress});
  final SaathiController c;
  final VoidCallback onLogoLongPress;

  @override
  Widget build(BuildContext context) {
    final Widget screen = switch (c.state) {
      SaathiState.splash => SplashScreen(c: c, onLogoLongPress: onLogoLongPress),
      SaathiState.setupProfile => ProfileSetupScreen(c: c),
      SaathiState.setupContacts => ContactSetupScreen(c: c),
      SaathiState.home => HomeScreen(c: c),
      SaathiState.listening => ListeningScreen(c: c),
      SaathiState.thinking => ThinkingScreen(c: c),
      SaathiState.confirm => ConfirmScreen(c: c),
      SaathiState.teachCard => TeachCardScreen(c: c),
      SaathiState.lessonStep => LessonStepScreen(c: c),
      SaathiState.lessonDone => LessonDoneScreen(c: c),
      SaathiState.moneyBlocked => MoneyBlockedScreen(c: c),
      SaathiState.askAgain => AskAgainScreen(c: c),
      SaathiState.notUnderstood => NotUnderstoodScreen(c: c),
      SaathiState.error => ErrorScreen(c: c),
      SaathiState.demoMessages => DemoMessagesScreen(c: c),
      SaathiState.demoDialer => DemoDialerScreen(c: c),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.012), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey('${c.state}-${c.lessonStepIndex}-${c.lessonReturnedFromApp}'),
        child: screen,
      ),
    );
  }
}

/// Fills the available height (so Spacers work) and scrolls on small phones.
class ScreenBody extends StatelessWidget {
  const ScreenBody({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 24),
    this.form = false,
  });
  final List<Widget> children;
  final EdgeInsets padding;
  /// Long forms (setup screens): a plain scrolling list, as tall as its content. The default
  /// fill-the-screen layout measures children with IntrinsicHeight, which under-measures text
  /// fields and dropdowns and overflows. No Spacer() in a form body.
  final bool form;

  @override
  Widget build(BuildContext context) {
    if (form) {
      return SingleChildScrollView(
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: Padding(
              padding: padding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

const _gap = SizedBox(height: 10);

// ----------------------------------------------------------------- 1. Splash

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, required this.c, required this.onLogoLongPress});
  final SaathiController c;
  final VoidCallback onLogoLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: StringsHi.splash.semanticsLabel,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1250),
                curve: const Cubic(0.16, 1, 0.3, 1),
                builder: (_, v, child) => SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Loop(
                        duration: const Duration(milliseconds: 2600),
                        builder: (_, t, __) => Opacity(
                          opacity: lerpD(0.5, 0.9, pingPong(t)),
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: SaathiColors.white.op(0.08),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Silver ring drawing itself around the logo
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: v,
                          strokeWidth: 2.5,
                          strokeCap: StrokeCap.round,
                          color: const Color.fromRGBO(235, 241, 248, 0.72),
                          backgroundColor: Colors.transparent,
                        ),
                      ),
                      Transform.scale(scale: lerpD(0.82, 1, v), child: Opacity(opacity: v, child: child)),
                    ],
                  ),
                ),
                child: SaathiLogo(
                  size: LogoSize.lg,
                  onLongPress: onLogoLongPress,
                  semanticLabel: StringsHi.common.saathiAvatarAlt,
                ),
              ),
              const SizedBox(height: 24),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1050),
                curve: const Interval(0.33, 1, curve: Cubic(0.16, 1, 0.3, 1)),
                builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
                ),
                child: Column(
                  children: [
                    Text(StringsHi.appName,
                        style: st(32, weight: FontWeight.w700, height: 1.2, shadows: kTextShadow)),
                    const SizedBox(height: 8),
                    Text(StringsHi.tagline, style: st(18, color: SaathiColors.white.op(0.75), height: 1.4)),
                  ],
                ),
              ),
              if (c.splashLockedByDebug) ...[
                const SizedBox(height: 32),
                SizedBox(
                  width: 240,
                  child: SaathiButton(
                    label: StringsHi.splash.skipButton,
                    icon: Icons.arrow_forward,
                    onPressed: c.home,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ 2. First setup

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.c});
  final SaathiController c;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> with _VoiceFormMixin<ProfileSetupScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  String _language = 'hinglish';

  @override
  SaathiController get c => widget.c;

  @override
  void initState() {
    super.initState();
    // Back from the contacts screen: keep what was already given.
    _name.text = widget.c.setupName;
    if (widget.c.setupAge > 0) _age.text = '${widget.c.setupAge}';
    _language = widget.c.setupLanguage;
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  void _continue() {
    final age = int.tryParse(_age.text.trim());
    if (_name.text.trim().isEmpty || age == null || age < 1 || age > 120) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Naam aur sahi umar likhiye.')));
      return;
    }
    widget.c.saveProfileDetails(name: _name.text, age: age, language: _language);
  }

  /// Name -> age -> language -> read back -> "haan" continues, "nahi" starts again.
  @override
  Future<void> runVoiceForm() async {
    final v = StringsHi.setupVoice;
    var askedSomething = false;
    // Only ask what is still empty (typed, or kept from before).
    if (_name.text.trim().isEmpty) {
      final nameAns = await askUntil(v.askName, v.askNameAgain, (x) => VoiceForm.cleanName(x) != null);
      if (nameAns == null) return giveUp();
      setState(() => _name.text = VoiceForm.cleanName(nameAns)!);
      askedSomething = true;
    }
    if (VoiceForm.parseAge(_age.text) == null) {
      final ageAns = await askUntil(v.askAge(_name.text), v.askAgeAgain, (x) => VoiceForm.parseAge(x) != null);
      if (ageAns == null) return giveUp();
      setState(() => _age.text = '${VoiceForm.parseAge(ageAns)}');
      askedSomething = true;
    }
    if (askedSomething) {
      final langAns = await askUntil(v.askLanguage, v.askLanguage, (x) => true);
      if (langAns == null) return giveUp();
      setState(() => _language = VoiceForm.parseLanguage(langAns));
    }

    final ok = await askYesNo(v.profileReadback(_name.text.trim(), VoiceForm.parseAge(_age.text)!, _language));
    if (ok == null) return giveUp();
    if (ok) {
      _continue();
    } else {
      // "Nahi": clear and ask everything again.
      setState(() {
        _name.clear();
        _age.clear();
      });
      restartVoiceForm();
    }
  }

  @override
  Widget build(BuildContext context) => ScreenBody(
        form: true,
        children: [
          voiceFormHeader(StringsHi.setup.title),
          const SizedBox(height: 24),
          Text(StringsHi.setup.namePrompt, style: st(20, weight: FontWeight.w600)),
          _gap,
          _setupField(_name, StringsHi.setup.contactName,
              textCapitalization: TextCapitalization.words, onTap: c.stopVoiceForm),
          const SizedBox(height: 18),
          Text(StringsHi.setup.agePrompt, style: st(20, weight: FontWeight.w600)),
          _gap,
          _setupField(_age, 'Umar', keyboardType: TextInputType.number, onTap: c.stopVoiceForm),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            key: ValueKey(_language),   // re-read initialValue when voice sets the language
            initialValue: _language,
            decoration: const InputDecoration(labelText: 'Bhasha'),
            items: const [
              DropdownMenuItem(value: 'hinglish', child: Text('Hinglish')),
              DropdownMenuItem(value: 'hindi', child: Text('Hindi')),
            ],
            onChanged: (value) => setState(() => _language = value ?? 'hinglish'),
          ),
          const SizedBox(height: 28),
          SaathiButton(label: StringsHi.setup.continueButton, icon: Icons.arrow_forward, onPressed: _continue),
        ],
      );
}

/// Fills a setup form by voice: Saathi asks each question, the answer goes into the field,
/// the elder can still type at any time (tapping a field stops the questions).
/// Starts by itself when the screen opens (hands-free), or with the "Bolkar bhariye" button.
mixin _VoiceFormMixin<T extends StatefulWidget> on State<T> {
  SaathiController get c;
  bool voiceRunning = false;
  bool _stopped = false;
  bool _restart = false;

  Future<void> runVoiceForm();

  @override
  void initState() {
    super.initState();
    if (Round2Config.handsFree && c.voiceFormAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) => startVoiceForm());
    }
  }

  Future<void> startVoiceForm() async {
    if (voiceRunning || !mounted) return;
    setState(() => voiceRunning = true);
    _stopped = false;
    _restart = false;
    try {
      await runVoiceForm();
    } finally {
      if (mounted) setState(() => voiceRunning = false);
    }
    if (_restart && mounted) unawaited(startVoiceForm());
  }

  void restartVoiceForm() => _restart = true;

  /// Voice "peeche" / "wapas": go to the previous screen. false = this screen has none.
  bool onVoiceBack() => false;

  static bool _saysBack(String text) => RegExp(r'(peeche|piche|pichhe|wapas|vapas)')
      .hasMatch(ContactMatcher.toRoman(text).toLowerCase());

  /// Ask; re-ask once with [retry] if the answer is empty or not [ok]. null = stopped / no luck.
  Future<String?> askUntil(String question, String retry, bool Function(String) ok) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final answer = await c.askByVoice(attempt == 0 ? question : retry);
      if (!mounted || answer == null) {
        _stopped = true;
        return null;
      }
      if (SaathiController.isStopCommand(answer)) {
        // "ruko" / "bas": stop the questions. "peeche" / "wapas": previous screen, if any.
        _stopped = true;
        if (_saysBack(answer) && onVoiceBack()) return null;
        unawaited(c.sayOnForm(StringsHi.setupVoice.stoppedTyping));
        return null;
      }
      if (answer.isNotEmpty && ok(answer)) return answer;
    }
    return null;
  }

  /// true = haan, false = nahi / badlo, null = stopped or unclear twice.
  Future<bool?> askYesNo(String question) async {
    final a = await askUntil(question, StringsHi.setupVoice.sayYesNo,
        (x) => SaathiController.parseConfirmAnswer(x) != null);
    if (a == null) return null;
    return SaathiController.parseConfirmAnswer(a) == ConfirmAnswer.yes;
  }

  /// No usable answer: say the form can be typed (unless the elder stopped it themselves).
  void giveUp() {
    if (_stopped || !mounted) return;
    unawaited(c.sayOnForm(StringsHi.setupVoice.typeInstead));
  }

  void stopVoice() {
    _stopped = true;
    c.stopVoiceForm();
  }

  /// Stop the questions without the "ruk gaya" line (the caller says something else).
  void stopVoiceSilently() {
    _stopped = true;
  }

  /// What Saathi is asking + what it heard + start/stop button.
  Widget voiceFormHeader(String title) {
    final asking = c.voiceFormPrompt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpeechCard(text: asking ?? title, isActiveVoice: voiceRunning),
        if (voiceRunning && c.transcript.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('"${c.transcript}"', textAlign: TextAlign.center,
              style: st(17, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
        ],
        if (c.voiceFormAvailable) ...[
          const SizedBox(height: 10),
          SaathiButton(
            label: voiceRunning ? StringsHi.setupVoice.typeButton : StringsHi.setupVoice.fillByVoiceButton,
            icon: voiceRunning ? Icons.keyboard_rounded : Icons.mic_rounded,
            onPressed: voiceRunning ? stopVoice : startVoiceForm,
            variant: SaathiButtonVariant.outlined,
          ),
        ],
      ],
    );
  }
}

class ContactSetupScreen extends StatefulWidget {
  const ContactSetupScreen({super.key, required this.c});
  final SaathiController c;

  @override
  State<ContactSetupScreen> createState() => _ContactSetupScreenState();
}

class _ContactSetupScreenState extends State<ContactSetupScreen> with _VoiceFormMixin<ContactSetupScreen> {
  /// Card 1: money decisions (required). Card 2: family (required). More cards: optional.
  final List<_ContactDraft> _drafts = [_ContactDraft('authoritative'), _ContactDraft('family')];
  static const _required = 2;

  @override
  SaathiController get c => widget.c;

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  @override
  bool onVoiceBack() {
    c.backToProfileSetup();
    return true;
  }

  Future<void> _save() async {
    c.stopVoiceForm();
    final contacts = <LocalContact>[];
    for (var i = 0; i < _drafts.length; i++) {
      final draft = _drafts[i];
      if (i >= _required && draft.isEmpty) continue; // optional and left empty
      if (!draft.isComplete) {
        final msg = switch (i) {
          0 => StringsHi.setup.missingMoney,
          1 => StringsHi.setup.missingFamily,
          _ => StringsHi.setup.validation,
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        unawaited(c.sayOnForm(msg));
        return;
      }
      contacts.add(LocalContact(
        id: 'contact-${DateTime.now().microsecondsSinceEpoch}-$i',
        name: draft.name.text.trim(),
        relation: draft.relation.text.trim(),
        phoneE164: VoiceForm.parsePhone(draft.phone.text)!,
        role: draft.role,
      ));
    }
    await widget.c.saveContacts(contacts);
  }

  /// Intro once, then each contact one question at a time (name -> number -> relation ->
  /// read-back). After the two required ones: "aur jodna hai?" -> another one, or save.
  @override
  Future<void> runVoiceForm() async {
    if (_drafts.every((d) => d.isEmpty)) {
      await c.sayOnForm(StringsHi.setupVoice.contactsIntro);
      if (!mounted || _stopped) return;
    }
    var i = _drafts.indexWhere((d) => !d.isComplete && !(d.isEmpty && _drafts.indexOf(d) >= _required));
    if (i < 0) i = _drafts.length;
    while (mounted) {
      if (i >= _drafts.length) {
        final more = await askYesNo(StringsHi.setupVoice.askMore);
        if (more == null) return giveUp();
        if (!more) {
          await _save();
          return;
        }
        setState(() => _drafts.add(_ContactDraft('family')));
      }
      final ok = await _fillContact(_drafts[i], i + 1);
      if (ok == null) return giveUp();
      if (ok) {
        i++;
      } else {
        setState(_drafts[i].clear); // "nahi" on the read-back: this contact again
      }
    }
  }

  /// One question at a time; fields already filled are not asked again.
  /// true = confirmed, false = "nahi", null = stopped / no luck.
  Future<bool?> _fillContact(_ContactDraft d, int n) async {
    final v = StringsHi.setupVoice;
    String? relation = d.relation.text.trim().isEmpty ? null : d.relation.text.trim();

    var name = d.name.text.trim();
    if (name.isEmpty) {
      final a = await askUntil(v.askContactName(n), v.askContactNameAgain, (x) => VoiceForm.cleanName(x) != null);
      if (a == null) return null;
      final got = VoiceForm.cleanName(a)!;
      final rel = VoiceForm.relationIn(a); // "Rahul, mera beta" -> relation too
      name = got;
      relation ??= rel;
      setState(() {
        d.name.text = got;
        if (rel != null && d.relation.text.trim().isEmpty) d.relation.text = rel;
      });
    }

    var phone = VoiceForm.parsePhone(d.phone.text);
    for (var attempt = 0; phone == null && attempt < 2; attempt++) {
      final a = await c.askByVoice(attempt == 0 ? v.askPhone(name) : v.askPhoneAgain);
      if (!mounted || a == null) {
        stopVoiceSilently(); // stopped by a tap: no "koi baat nahi" line
        return null;
      }
      if (SaathiController.isStopCommand(a)) {
        _stopByVoiceHere(a);
        return null;
      }
      if (a.isEmpty) continue;
      phone = (await c.parseContactSpeech(a)).phone;
    }
    final gotPhone = phone;
    if (gotPhone == null) return null;
    setState(() => d.phone.text = gotPhone);

    if (relation == null) {
      final a = await askUntil(v.askRelation(name), v.askRelationAgain, (x) => VoiceForm.cleanRelation(x) != null);
      if (a == null) return null;
      final got = VoiceForm.cleanRelation(a)!;
      relation = got;
      setState(() => d.relation.text = got);
    }

    return askYesNo(v.contactReadback(name, relation, VoiceForm.speakablePhone(gotPhone)));
  }

  void _stopByVoiceHere(String said) {
    stopVoiceSilently();
    if (RegExp(r'(peeche|piche|pichhe|wapas|vapas)').hasMatch(ContactMatcher.toRoman(said).toLowerCase())) {
      onVoiceBack();
    } else {
      unawaited(c.sayOnForm(StringsHi.setupVoice.stoppedTyping));
    }
  }

  @override
  Widget build(BuildContext context) => ScreenBody(
        form: true,
        children: [
          voiceFormHeader(StringsHi.setup.contactTitle),
          const SizedBox(height: 14),
          for (var i = 0; i < _drafts.length; i++) ...[
            _ContactFields(
              draft: _drafts[i],
              title: switch (i) {
                0 => StringsHi.setup.moneyCardTitle,
                1 => StringsHi.setup.familyCardTitle,
                _ => StringsHi.setup.extraCardTitle,
              },
              hint: i == 0 ? StringsHi.setup.moneyCardHint : null,
              onTap: c.stopVoiceForm,
            ),
            const SizedBox(height: 10),
          ],
          TextButton.icon(
            onPressed: () => setState(() => _drafts.add(_ContactDraft('family'))),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(StringsHi.setup.addContact),
          ),
          const SizedBox(height: 16),
          SaathiButton(label: StringsHi.setup.startButton, icon: Icons.check_rounded, onPressed: _save),
          _gap,
          SaathiButton(
            label: StringsHi.setup.backButton,
            icon: Icons.arrow_back_rounded,
            onPressed: c.backToProfileSetup,
            variant: SaathiButtonVariant.outlined,
          ),
        ],
      );
}

class _ContactDraft {
  _ContactDraft(this.role);
  /// Fixed by the card's place: 'authoritative' (money decisions) or 'family'.
  final String role;
  final name = TextEditingController();
  final relation = TextEditingController();
  final phone = TextEditingController();

  bool get isEmpty => name.text.trim().isEmpty && relation.text.trim().isEmpty && phone.text.trim().isEmpty;
  bool get isComplete =>
      name.text.trim().isNotEmpty && relation.text.trim().isNotEmpty && VoiceForm.parsePhone(phone.text) != null;

  void clear() {
    name.clear();
    relation.clear();
    phone.clear();
  }

  void dispose() {
    name.dispose();
    relation.dispose();
    phone.dispose();
  }
}

class _ContactFields extends StatelessWidget {
  const _ContactFields({required this.draft, required this.title, this.hint, this.onTap});
  final _ContactDraft draft;
  final String title;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _glassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: st(17, weight: FontWeight.w700)),
            if (hint != null) Text(hint!, style: st(14, color: SaathiColors.white.op(0.75), height: 1.3)),
            _setupField(draft.name, StringsHi.setup.contactName,
                textCapitalization: TextCapitalization.words, onTap: onTap),
            _setupField(draft.phone, StringsHi.setup.phone, keyboardType: TextInputType.phone, onTap: onTap),
            _setupField(draft.relation, StringsHi.setup.relation, onTap: onTap),
          ],
        ),
      );
}

Widget _setupField(
  TextEditingController controller,
  String label, {
  TextInputType keyboardType = TextInputType.text,
  TextCapitalization textCapitalization = TextCapitalization.none,
  VoidCallback? onTap,
}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        onTap: onTap,   // typing stops the voice questions
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        style: st(18),
        decoration: InputDecoration(labelText: label, filled: true),
      ),
    );

// ------------------------------------------------------------------- 3. Home

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    return ScreenBody(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        SpeechCard(text: c.greeting),
        if (c.homeWaiting) ...[
          const SizedBox(height: 10),
          Text(StringsHi.home.waitingHint, textAlign: TextAlign.center,
              style: st(16, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
        ],
        const Spacer(),
        if (c.contactChoices.isNotEmpty) ...[
          for (final contact in c.contactChoices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SaathiButton(
                label: '${contact.name} (${contact.relation})',
                icon: Icons.person_outline_rounded,
                onPressed: () => c.chooseContact(contact),
                variant: SaathiButtonVariant.outlined,
              ),
            ),
        ],
        Center(
          child: VoiceOrb(
            mode: OrbMode.idle,
            onTap: () => c.onMic(),
            semanticLabel: StringsHi.home.micSemantics,
          ),
        ),
        const Spacer(),
        Text(
          StringsHi.home.examplesHeading,
          textAlign: TextAlign.center,
          style: st(18, color: SaathiColors.white.op(0.75), letterSpacing: 0.3),
        ),
        _gap,
        _ExampleChips(c: c),
        const SizedBox(height: 16),
        Center(
          child: SaathiButton(
            label: StringsHi.home.micLabel,
            semanticLabel: StringsHi.home.micSemantics,
            icon: Icons.mic,
            onPressed: () => c.onMic(),
            fullWidth: false,
          ),
        ),
      ],
    );
  }
}

class _ExampleChips extends StatelessWidget {
  const _ExampleChips({required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ExampleChip(
          title: StringsHi.home.exampleOne,
          onTap: () => c.onExampleChipTap(StringsHi.home.exampleOne),
        ),
        _gap,
        ExampleChip(
          title: StringsHi.home.exampleTwo,
          onTap: () => c.onExampleChipTap(StringsHi.home.exampleTwo),
        ),
      ],
    );
  }
}

Widget _stopButton(SaathiController c) => SaathiButton(
      label: StringsHi.common.stopButton,
      semanticLabel: StringsHi.common.stopSemantics,
      icon: Icons.stop_rounded,
      onPressed: c.home,
      variant: SaathiButtonVariant.danger,
    );

// -------------------------------------------------------------- 3. Listening

class ListeningScreen extends StatelessWidget {
  const ListeningScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final words = c.transcript.trim().isEmpty ? StringsHi.listening.waitingTranscript : c.transcript;
    return ScreenBody(
      children: [
        SpeechCard(text: StringsHi.listening.speechPrompt, isActiveVoice: true),
        const Spacer(),
        Center(
          child: VoiceOrb(mode: OrbMode.listening, semanticLabel: StringsHi.listening.micListeningSemantics),
        ),
        const SizedBox(height: 24),
        Semantics(
          liveRegion: true,
          child: Text(
            words,
            textAlign: TextAlign.center,
            style: st(25, weight: FontWeight.w600, shadows: kTextShadow),
          ),
        ),
        const Spacer(),
        _stopButton(c),
      ],
    );
  }
}

// --------------------------------------------------------------- 4. Thinking

class ThinkingScreen extends StatelessWidget {
  const ThinkingScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: StringsHi.thinking.semanticsLabel,
      child: ScreenBody(
        children: [
          SpeechCard(text: StringsHi.thinking.speechText),
          const Spacer(),
          const Center(child: VoiceOrb(mode: OrbMode.thinking)),
          const SizedBox(height: 24),
          if (c.transcript.isNotEmpty)
            Text(
              '“${c.transcript}”',
              textAlign: TextAlign.center,
              style: st(19, color: SaathiColors.white.op(0.85), height: 1.4),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 5. Confirm

Widget _glassCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(14), double radius = 22}) =>
    Container(
      padding: padding,
      decoration: BoxDecoration(
        color: SaathiColors.glass.op(0.36),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: SaathiColors.white.op(0.25)),
        boxShadow: [BoxShadow(color: Colors.black.op(0.2), blurRadius: 28, offset: const Offset(0, 12))],
      ),
      child: child,
    );

class ConfirmScreen extends StatelessWidget {
  const ConfirmScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final isMessage = c.confirmAction == ConfirmAction.message;
    final isLink = c.confirmAction == ConfirmAction.link;
    final contact = c.confirmContact;
    final question = isLink
        ? StringsHi.confirm.linkQuestion(c.confirmLinkKind, c.confirmQuery)
        : isMessage
            ? StringsHi.confirm.messageQuestion(contact?.name ?? '', c.confirmMessage)
            : StringsHi.confirm.callQuestion(contact?.name ?? '');
    final icon = isLink
        ? switch (c.confirmLinkKind) {
            'youtube' => Icons.play_circle_fill_rounded,
            'maps' => Icons.map_rounded,
            _ => Icons.search_rounded,
          }
        : isMessage
            ? Icons.sms_rounded
            : Icons.call_rounded;
    final label = isLink
        ? StringsHi.confirm.linkLabel(c.confirmLinkKind)
        : isMessage
            ? StringsHi.confirm.messageLabel
            : StringsHi.confirm.callLabel;
    final value = isLink ? c.confirmQuery : (isMessage ? c.confirmMessage : (contact?.name ?? ''));
    return ScreenBody(
      children: [
        SpeechCard(text: question, isActiveVoice: true),
        const SizedBox(height: 10),
        Text(StringsHi.confirm.voiceHint, textAlign: TextAlign.center,
            style: st(16, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
        const Spacer(),
        _glassCard(
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SaathiColors.white.op(0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SaathiColors.white.op(0.2)),
                ),
                  child: Icon(icon, size: 28, color: SaathiColors.sky),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: st(15, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
                    Text(value, style: st(21, weight: FontWeight.w700, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        SaathiButton(
          label: StringsHi.confirm.yesButton,
          semanticLabel: StringsHi.confirm.yesSemantics,
          icon: Icons.check_rounded,
          onPressed: () => c.onConfirm(ConfirmAnswer.yes),
        ),
        _gap,
        SaathiButton(
          label: StringsHi.confirm.editButton,
          semanticLabel: StringsHi.confirm.editSemantics,
          icon: Icons.mic_none_rounded,
          onPressed: () => c.onConfirm(ConfirmAnswer.edit),
          variant: SaathiButtonVariant.outlined,
        ),
        _gap,
        SaathiButton(
          label: StringsHi.confirm.noButton,
          semanticLabel: StringsHi.confirm.noSemantics,
          icon: Icons.close_rounded,
          onPressed: () => c.onConfirm(ConfirmAnswer.no),
          variant: SaathiButtonVariant.text,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- 6. Teach card

class TeachCardScreen extends StatelessWidget {
  const TeachCardScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final imageUrl = c.confirmAction == ConfirmAction.call
        ? Round2Config.dialerDemoImageUrl
        : Round2Config.messageDemoImageUrl;
    final fallback = Container(
      color: SaathiColors.white.op(0.1),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.play_arrow_rounded, size: 48, color: SaathiColors.amberSoft),
          const SizedBox(height: 10),
          Text(StringsHi.teachCard.speechText,
              textAlign: TextAlign.center, style: st(18, weight: FontWeight.w600)),
        ],
      ),
    );

    return ScreenBody(
      children: [
        SpeechCard(text: StringsHi.teachCard.speechText, isActiveVoice: true),
        const Spacer(),
        _glassCard(
          padding: const EdgeInsets.all(12),
          radius: 24,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Semantics(
                    image: true,
                    label: StringsHi.teachCard.illustrationAlt,
                    child: imageUrl.isEmpty
                        ? fallback
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => fallback,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                StringsHi.teachCard.illustrationCaption,
                textAlign: TextAlign.center,
                style: st(18, color: SaathiColors.white.op(0.9)),
              ),
            ],
          ),
        ),
        const Spacer(),
        SaathiButton(
          label: StringsHi.teachCard.doneButton,
          icon: Icons.check_rounded,
          onPressed: c.finishTeachCard,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 7. Lesson step

class LessonStepScreen extends StatelessWidget {
  const LessonStepScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final steps = c.lessonSteps;
    final i = c.lessonStepIndex.clamp(0, steps.length - 1);
    final step = steps[i];

    return ScreenBody(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Semantics(
          label: StringsHi.lesson.stepSemantics(i + 1, steps.length),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var d = 0; d < steps.length; d++) ...[
                if (d > 0) const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: d == i ? 44 : (d < i ? 24 : 16),
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: d == i
                        ? SaathiColors.saffron
                        : d < i
                            ? SaathiColors.skyBright
                            : SaathiColors.white.op(0.3),
                    border: d == i ? Border.all(color: SaathiColors.white.op(0.65), width: 2) : null,
                    boxShadow: d == i
                        ? [BoxShadow(color: SaathiColors.saffron.op(0.65), blurRadius: 12)]
                        : null,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (c.lessonTitle != null) ...[
          Text(c.lessonTitle!, textAlign: TextAlign.center,
              style: st(19, weight: FontWeight.w700, color: SaathiColors.sky, height: 1.3)),
          const SizedBox(height: 10),
        ],
        SpeechCard(text: step.instruction, isActiveVoice: true),
        const SizedBox(height: 10),
        Text(StringsHi.lesson.voiceHint, textAlign: TextAlign.center,
            style: st(16, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
        const Spacer(),
        if (step.showMockup) PhoneStepMockup(step: step),
        const Spacer(),
        const SizedBox(height: 14),
        if (c.lessonHasVideo) ...[
          SaathiButton(
            label: StringsHi.lesson.videoButton,
            icon: Icons.play_circle_fill_rounded,
            onPressed: () => c.openLessonVideo(),
          ),
          _gap,
        ],
        SaathiButton(
          label: StringsHi.lesson.nextButton,
          icon: Icons.arrow_forward_rounded,
          onPressed: c.next,
        ),
        _gap,
        SaathiButton(
          label: StringsHi.lesson.repeatButton,
          icon: Icons.replay_rounded,
          onPressed: c.repeatStep,
          variant: SaathiButtonVariant.outlined,
        ),
        _gap,
        _stopButton(c),
      ],
    );
  }
}

// ------------------------------------------------------------ 8. Lesson done

class LessonDoneScreen extends StatelessWidget {
  const LessonDoneScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final returned = c.lessonReturnedFromApp;
    return ScreenBody(
      children: [
        SpeechCard(
          text: returned ? StringsHi.lessonDone.afterReturnSpeech : StringsHi.lessonDone.speechText,
          isActiveVoice: true,
        ),
        const Spacer(),
        Center(
          child: Semantics(
            label: StringsHi.lessonDone.successBadgeSemantics,
            child: SizedBox(
              width: 144,
              height: 144,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Loop(
                    duration: const Duration(milliseconds: 2600),
                    builder: (_, t, __) {
                      final k = pingPong(t);
                      return Transform.scale(
                        scale: lerpD(0.98, 1.1, k),
                        child: Opacity(
                          opacity: lerpD(0.5, 0.9, k),
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: SaathiColors.saffron.op(0.3),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Container(
                    margin: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: SaathiColors.white.op(0.1),
                      border: Border.all(color: SaathiColors.saffron.op(0.5)),
                    ),
                  ),
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: SaathiColors.saffron,
                      border: Border.all(color: SaathiColors.white, width: 4),
                      boxShadow: [
                        BoxShadow(color: SaathiColors.saffron.op(0.5), blurRadius: 34, offset: const Offset(0, 14)),
                      ],
                    ),
                    child: const Icon(Icons.check_rounded, size: 52, color: SaathiColors.inkDeep),
                  ),
                ],
              ),
            ),
          ),
        ),
        Text(StringsHi.lessonDone.voiceHint, textAlign: TextAlign.center,
            style: st(16, weight: FontWeight.w600, color: SaathiColors.sky, height: 1.3)),
        const Spacer(),
        if (!returned)
          SaathiButton(
            label: StringsHi.lessonDone.openMessagesButton,
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: c.openMessagesFromLesson,
          )
        else ...[
          SaathiButton(
            label: StringsHi.lessonDone.afterReturnYes,
            icon: Icons.check_rounded,
            onPressed: () => c.confirmLessonOutcome(true),
          ),
          _gap,
          SaathiButton(
            label: StringsHi.lessonDone.afterReturnRetry,
            icon: Icons.replay_rounded,
            onPressed: () => c.confirmLessonOutcome(false),
            variant: SaathiButtonVariant.outlined,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------- 9. Money blocked

class MoneyBlockedScreen extends StatelessWidget {
  const MoneyBlockedScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    return ScreenBody(
      children: [
        SpeechCard(text: StringsHi.moneyBlocked.speechText),
        const Spacer(),
        Center(
          child: Semantics(
            label: StringsHi.moneyBlocked.shieldSemantics,
            child: Container(
              width: 144,
              height: 144,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF38BDF8).op(0.15),
                border: Border.all(color: SaathiColors.sky.op(0.3)),
              ),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SaathiColors.glass.op(0.45),
                  border: Border.all(color: SaathiColors.sky.op(0.45)),
                  boxShadow: [BoxShadow(color: Colors.black.op(0.28), blurRadius: 32, offset: const Offset(0, 14))],
                ),
                child: const Icon(Icons.verified_user_outlined, size: 50, color: SaathiColors.sky),
              ),
            ),
          ),
        ),
        const Spacer(),
        SaathiButton(
          label: StringsHi.moneyBlocked.okButton,
          icon: Icons.check_rounded,
          onPressed: c.home,
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- 10. Ask again

class AskAgainScreen extends StatelessWidget {
  const AskAgainScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    final words = c.transcript.trim().isEmpty ? StringsHi.askAgain.listeningHint : c.transcript;
    return ScreenBody(
      children: [
        SpeechCard(text: c.askAgainPrompt, isActiveVoice: true),
        const Spacer(),
        Center(
          child: VoiceOrb(
            mode: OrbMode.listening,
            onTap: () => c.onMic(),
            semanticLabel: StringsHi.listening.micListeningSemantics,
          ),
        ),
        const SizedBox(height: 24),
        Semantics(
          liveRegion: true,
          child: Text(words, textAlign: TextAlign.center, style: st(22, shadows: kTextShadow, height: 1.4)),
        ),
        if (c.contactChoices.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final contact in c.contactChoices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SaathiButton(
                label: '${contact.name} (${contact.relation})',
                icon: Icons.person_outline_rounded,
                variant: SaathiButtonVariant.outlined,
                onPressed: () => c.chooseContact(contact),
              ),
            ),
        ],
        const Spacer(),
        _stopButton(c),
      ],
    );
  }
}

// --------------------------------------------------------- 11. Not understood

class NotUnderstoodScreen extends StatelessWidget {
  const NotUnderstoodScreen({super.key, required this.c});
  final SaathiController c;

  @override
  Widget build(BuildContext context) {
    return ScreenBody(
      children: [
        SpeechCard(text: StringsHi.notUnderstood.speechText),
        const Spacer(),
        _ExampleChips(c: c),
        const Spacer(),
        SaathiButton(
          label: StringsHi.notUnderstood.tryAgainButton,
          icon: Icons.mic,
          onPressed: () => c.onMic(),
        ),
      ],
    );
  }
}

// ------------------------------------------------- 12. Error (only text input)

class ErrorScreen extends StatefulWidget {
  const ErrorScreen({super.key, required this.c});
  final SaathiController c;

  @override
  State<ErrorScreen> createState() => _ErrorScreenState();
}

class _ErrorScreenState extends State<ErrorScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _text.text.trim();
    if (v.isEmpty) return;
    widget.c.submitText(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ScreenBody(
      children: [
        SpeechCard(text: c.errorText),
        const Spacer(),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SaathiColors.errorRed.op(0.35),
              border: Border.all(color: SaathiColors.white.op(0.25)),
              boxShadow: [BoxShadow(color: Colors.black.op(0.25), blurRadius: 28, offset: const Offset(0, 12))],
            ),
            child: const Icon(Icons.wifi_off_rounded, size: 40, color: SaathiColors.white),
          ),
        ),
        const Spacer(),
        Text(StringsHi.error.fallbackLabel, style: st(18, weight: FontWeight.w600)),
        _gap,
        TextField(
          controller: _text,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
          textInputAction: TextInputAction.send,
          style: st(20),
          cursorColor: SaathiColors.white,
          decoration: InputDecoration(
            hintText: StringsHi.common.typeInsteadPlaceholder,
            hintStyle: st(18, color: SaathiColors.white.op(0.65)),
            filled: true,
            fillColor: SaathiColors.glass.op(0.55),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: SaathiColors.white.op(0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: SaathiColors.white, width: 2),
            ),
          ),
        ),
        _gap,
        SaathiButton(
          label: StringsHi.error.retryButton,
          icon: Icons.send_rounded,
          onPressed: _text.text.trim().isEmpty ? null : _submit,
        ),
        _gap,
        SaathiButton(
          label: StringsHi.error.tryAgainListeningButton,
          icon: Icons.mic_none_rounded,
          onPressed: () => c.onMic(),
          variant: SaathiButtonVariant.outlined,
        ),
      ],
    );
  }
}
