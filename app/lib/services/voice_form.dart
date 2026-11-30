import 'contact_matcher.dart';

/// Pure helpers that turn spoken answers on the setup screens into form values.
/// hi-IN speech recognition often returns Devanagari ("मेरा नाम शशांक है", "७५"),
/// so every helper accepts both scripts.
class VoiceForm {
  VoiceForm._();

  static const _devDigits = '०१२३४५६७८९';

  /// "७५" -> "75". Other text unchanged.
  static String asciiDigits(String text) {
    final out = StringBuffer();
    for (final ch in text.split('')) {
      final i = _devDigits.indexOf(ch);
      out.write(i >= 0 ? '$i' : ch);
    }
    return out.toString();
  }

  /// Words that wrap an answer but are not part of it ("mera naam ... hai", "inka number ...").
  static const _fillers = {
    'mera', 'meri', 'mere', 'naam', 'nam', 'name', 'hai', 'he', 'hain', 'hoon', 'hun', 'hu', 'main',
    'mai', 'me', 'mein', 'my', 'is', 'ka', 'ki', 'ke', 'ko', 'inka', 'inki', 'unka', 'unki', 'iska',
    'number', 'nambar', 'mobile', 'phone', 'fon', 'aur', 'and', 'ji', 'jee', 'ye', 'yeh', 'wo', 'woh',
    'vo', 'mujhe', 'log', 'kehte', 'bulate', 'contact', 'umar', 'umra', 'saal', 'sal', 'varsh', 'baras',
    'the', 'a', 'haan', 'han', 'ha', 'ok', 'okay', 'lagte', 'lagti', 'hamara', 'hamari', 'hamare',
  };

  /// Relation words people say with a name ("Rahul, mera beta"). Roman form -> label shown.
  static const relations = {
    'beta': 'Beta', 'beti': 'Beti', 'bhai': 'Bhai', 'bhaiya': 'Bhaiya', 'bhaiyya': 'Bhaiya',
    'behen': 'Behen', 'bahen': 'Behen', 'bahan': 'Behen', 'didi': 'Didi', 'patni': 'Patni',
    'pati': 'Pati', 'wife': 'Patni', 'husband': 'Pati', 'bahu': 'Bahu', 'damad': 'Damad',
    'damaad': 'Damad', 'pota': 'Pota', 'poti': 'Poti', 'nati': 'Nati', 'natin': 'Natin',
    'dost': 'Dost', 'mitra': 'Mitra', 'friend': 'Dost', 'son': 'Beta', 'daughter': 'Beti',
    'brother': 'Bhai', 'sister': 'Behen', 'maa': 'Maa', 'ma': 'Maa', 'mummy': 'Mummy',
    'papa': 'Papa', 'pita': 'Pita', 'chacha': 'Chacha', 'chachi': 'Chachi', 'mama': 'Mama',
    'mami': 'Mami', 'bua': 'Bua', 'mausi': 'Mausi', 'padosi': 'Padosi', 'doctor': 'Doctor',
    'devar': 'Devar', 'jija': 'Jija', 'saala': 'Saala', 'sala': 'Saala', 'nanad': 'Nanad',
  };

  static List<String> _tokens(String text) =>
      asciiDigits(text).split(RegExp(r'[\s,.।!?]+')).where((t) => t.isNotEmpty).toList();

  static String _roman(String token) =>
      ContactMatcher.toRoman(token).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static bool _isNumberish(String token) => RegExp(r'^[+0-9-]+$').hasMatch(token);

  static String _title(String w) =>
      RegExp(r'^[a-z]').hasMatch(w) ? '${w[0].toUpperCase()}${w.substring(1)}' : w;

  /// "mera naam shashank hai" -> "Shashank", "मेरा नाम शशांक है" -> "शशांक".
  /// Drops filler words, numbers and relation words. Keeps the script the name was said in
  /// (the contact matcher handles both). null = no name left.
  static String? cleanName(String text) {
    final kept = _tokens(text).where((t) {
      if (_isNumberish(t)) return false;
      final r = _roman(t);
      return r.isNotEmpty && !_fillers.contains(r) && !relations.containsKey(r);
    }).map(_title).toList();
    if (kept.isEmpty) return null;
    return kept.take(3).join(' ');
  }

  /// First relation word in the answer, as a label ("mera beta" -> "Beta"). null = none.
  static String? relationIn(String text) {
    for (final t in _tokens(text)) {
      final label = relations[_roman(t)];
      if (label != null) return label;
    }
    return null;
  }

  /// Relation answer: a known relation word, else the answer without fillers ("Padosan").
  static String? cleanRelation(String text) => relationIn(text) ?? cleanName(text);

  /// "meri umar 72 saal hai" / "७२" -> 72. Only 1..120.
  static int? parseAge(String text) {
    final m = RegExp(r'\d{1,3}').firstMatch(asciiDigits(text));
    final age = m == null ? null : int.tryParse(m.group(0)!);
    return age != null && age >= 1 && age <= 120 ? age : null;
  }

  /// Indian mobile from speech: "98765 43210", "+91 98765-43210", "९८७६५४३२१०" -> "+919876543210".
  /// A full "+<country>…" number is kept as is. null = not a whole number.
  static String? parsePhone(String text) {
    var digits = asciiDigits(text).replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) {
      return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(digits) ? digits : null;
    }
    digits = digits.replaceAll('+', '');
    if (digits.startsWith('91') && digits.length == 12) digits = digits.substring(2);
    if (digits.startsWith('0') && digits.length == 11) digits = digits.substring(1);
    return digits.length == 10 ? '+91$digits' : null;
  }

  /// "hindi" when they ask for Hindi (and not Hinglish), else "hinglish".
  static String parseLanguage(String text) {
    final r = _tokens(text).map(_roman).toSet();
    final hinglish = r.any((w) => w.contains('hinglish') || w == 'english' || w == 'angrezi' || w == 'mix');
    final hindi = r.any((w) => w == 'hindi' || w == 'hndi' || w == 'shuddh');
    return hindi && !hinglish ? 'hindi' : 'hinglish';
  }

  /// "+919876543210" -> "9 8 7 6 5, 4 3 2 1 0" so text-to-speech reads it digit by digit.
  static String speakablePhone(String e164) {
    var d = e164.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length != 10) return d.split('').join(' ');
    return '${d.substring(0, 5).split('').join(' ')}, ${d.substring(5).split('').join(' ')}';
  }
}
