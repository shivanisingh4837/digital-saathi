import '../models/local_contact.dart';

class ContactMatch {
  const ContactMatch(this.contacts, [this.phrases = const {}]);
  final List<LocalContact> contacts;

  /// contact id -> the words in the sentence that named it, exactly as said
  /// ("प्रिया", "beti", "Sharma ji"). Sent to /api/understand as `contact`.
  final Map<String, String> phrases;

  LocalContact? get unique => contacts.length == 1 ? contacts.single : null;
  bool get ambiguous => contacts.length > 1;
  String? phraseFor(LocalContact contact) => phrases[contact.id];
}

/// Finds saved contacts named in what the elder said.
///
/// Chrome / Android Hindi speech recognition (hi-IN) writes DEVANAGARI ("प्रिया को बोलो"),
/// while contacts are usually saved in Roman letters ("Priya", "beti"). Both sides are turned
/// into simple Roman letters first, so "प्रिया" matches "Priya" and "बेटी" matches "beti".
/// Words of 5+ letters may differ by one letter ("kamala" ~ "kamla"); shorter words must be
/// exact, so "beti" never matches "beta".
class ContactMatcher {
  ContactMatch match(String transcript, List<LocalContact> contacts) {
    final original = _tokens(transcript);            // words as said
    final words = original.map(_normalize).toList(); // same words, simple Roman
    final found = <LocalContact>[];
    final phrases = <String, String>{};
    for (final contact in contacts) {
      // Longest term first: "Sharma ji" is preferred over "Sharma".
      final terms = <String>{contact.name, contact.relation, ...contact.aliases}
          .map((t) => _tokens(t).map(_normalize).toList())
          .where((t) => t.isNotEmpty && t.join().length >= 2)
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      for (final term in terms) {
        final at = _indexOf(words, term);
        if (at >= 0) {
          found.add(contact);
          phrases[contact.id] = original.sublist(at, at + term.length).join(' ');
          break;
        }
      }
    }
    return ContactMatch(found, phrases);
  }

  /// Words without punctuation, in the original script and spelling.
  static List<String> _tokens(String value) => value
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();

  /// One word -> lowercase simple Roman (Devanagari transliterated).
  static String _normalize(String word) => _simplify(toRoman(word).toLowerCase());

  /// Spelling variants that mean the same sound.
  static String _simplify(String w) => w
      .replaceAll('aa', 'a')
      .replaceAll('ee', 'i')
      .replaceAll('oo', 'u')
      .replaceAll('ph', 'f')
      .replaceAll('w', 'v');

  /// Index of [term] (a word sequence) in [words], or -1.
  static int _indexOf(List<String> words, List<String> term) {
    for (var i = 0; i + term.length <= words.length; i++) {
      var ok = true;
      for (var j = 0; j < term.length; j++) {
        if (!_sameWord(words[i + j], term[j])) {
          ok = false;
          break;
        }
      }
      if (ok) return i;
    }
    return -1;
  }

  static bool _sameWord(String a, String b) {
    if (a == b) return true;
    if (a.length < 5 || b.length < 5 || a[0] != b[0]) return false;
    return _distanceAtMostOne(a, b);
  }

  static bool _distanceAtMostOne(String a, String b) {
    if ((a.length - b.length).abs() > 1) return false;
    var i = 0, j = 0, edits = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        i++;
        j++;
        continue;
      }
      if (++edits > 1) return false;
      if (a.length > b.length) {
        i++;
      } else if (b.length > a.length) {
        j++;
      } else {
        i++;
        j++;
      }
    }
    return edits + (a.length - i) + (b.length - j) <= 1;
  }

  // ---- Devanagari -> simple Roman (for matching only) -------------------------------
  static final _devanagari = RegExp(r'[ऀ-ॿ]');

  static const _consonants = {
    'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'n',
    'च': 'ch', 'छ': 'chh', 'ज': 'j', 'झ': 'jh', 'ञ': 'n',
    'ट': 't', 'ठ': 'th', 'ड': 'd', 'ढ': 'dh', 'ण': 'n',
    'त': 't', 'थ': 'th', 'द': 'd', 'ध': 'dh', 'न': 'n',
    'प': 'p', 'फ': 'f', 'ब': 'b', 'भ': 'bh', 'म': 'm',
    'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 'sh', 'ष': 'sh', 'स': 's', 'ह': 'h',
  };
  static const _nukta = {'ड': 'r', 'ढ': 'rh', 'क': 'q', 'ख': 'kh', 'ग': 'g', 'ज': 'z', 'फ': 'f'};
  static const _vowels = {
    'अ': 'a', 'आ': 'a', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', 'ए': 'e', 'ऐ': 'ai',
    'ओ': 'o', 'औ': 'au', 'ऋ': 'ri', 'ऑ': 'o',
  };
  static const _matras = {
    'ा': 'a', 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u', 'े': 'e', 'ै': 'ai',
    'ो': 'o', 'ौ': 'au', 'ृ': 'ri', 'ॉ': 'o', 'ॅ': 'e',
  };
  static const _virama = '्';
  static const _nuktaSign = '़';

  /// "प्रिया को बोलो" -> "priya ko bolo". Text without Devanagari is returned unchanged.
  static String toRoman(String text) {
    if (!_devanagari.hasMatch(text)) return text;
    final chars = text.split('');
    final out = StringBuffer();
    for (var i = 0; i < chars.length; i++) {
      final c = chars[i];
      final next = i + 1 < chars.length ? chars[i + 1] : '';
      if (_consonants.containsKey(c)) {
        var roman = _consonants[c]!;
        var k = i + 1;
        if (next == _nuktaSign) {
          roman = _nukta[c] ?? roman;
          k++;
        }
        out.write(roman);
        final after = k < chars.length ? chars[k] : '';
        final atWordEnd = after.isEmpty || !_devanagari.hasMatch(after) ||
            after == '।' || after == '॥';
        // Inherent "a": not before a vowel sign or virama, and not at the end of a word.
        if (!_matras.containsKey(after) && after != _virama && !atWordEnd) out.write('a');
        i = k - 1;
      } else if (_matras.containsKey(c)) {
        out.write(_matras[c]);
      } else if (_vowels.containsKey(c)) {
        out.write(_vowels[c]);
      } else if (c == 'ं') {
        out.write('n');
      } else if (c == 'ँ') {
        // nasal only ("माँ" -> "ma"), no letter
      } else if (c == 'ः') {
        out.write('h');
      } else if (c == _virama || c == _nuktaSign) {
        // handled with the consonant
      } else if (c == '।' || c == '॥') {
        out.write(' ');
      } else {
        out.write(c);
      }
    }
    return out.toString();
  }
}
