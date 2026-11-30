import '../models/contact.dart';

/// How a contact was recognised in the text.
enum MatchKind { name, alias, relation }

/// One saved contact found in the text.
class ContactMatch {
  final Contact contact;

  /// The words exactly as they appear in the transcript, e.g. "Priya", "Sharma ji", "beti".
  /// This is what the app sends to the backend as `contact`.
  final String matchedText;

  /// Word positions in the transcript: [startWord, endWord).
  final int startWord;
  final int endWord;
  final MatchKind kind;

  /// 1.0 = exact, lower = small spelling difference (fuzzy).
  final double score;

  const ContactMatch({
    required this.contact,
    required this.matchedText,
    required this.startWord,
    required this.endWord,
    required this.kind,
    required this.score,
  });

  int get wordCount => endWord - startWord;
}

/// Result of matching one transcript against the saved contacts.
class ContactMatchResult {
  /// All contacts that matched equally well. Empty = no contact in the text.
  /// More than one = ambiguous (e.g. two contacts saved as "beta"): ask the elder.
  final List<ContactMatch> best;

  const ContactMatchResult(this.best);

  bool get found => best.isNotEmpty;
  bool get isAmbiguous => best.length > 1;

  /// The single contact, when exactly one matched.
  ContactMatch? get single => best.length == 1 ? best.first : null;

  /// Value for the `contact` field of POST /api/understand, or null to leave it out.
  /// Sent even when ambiguous: the backend only needs to know WHERE the contact is in the text.
  String? get contactForApi => found ? best.first.matchedText : null;
}

/// Finds a saved contact's name, alias or relation word in a transcript.
///
/// Rules:
///  * phrases of up to [maxWords] words are compared ("sharma ji", "doctor sahab")
///  * longer phrase wins, then exact over fuzzy, then name/alias over relation, then earliest
///  * fuzzy only for words of 4+ letters, similarity >= [fuzzyThreshold] ("pria" ~ "priya")
///  * command words ("call", "message", "ko" ...) never count as a contact
class ContactMatcher {
  final int maxWords;
  final double fuzzyThreshold;

  const ContactMatcher({this.maxWords = 3, this.fuzzyThreshold = 0.8});

  /// Relation key (stored on the contact) -> words the elder may say.
  static const Map<String, List<String>> relationWords = {
    'beti': ['beti', 'bitiya', 'betiya', 'daughter'],
    'beta': ['beta', 'bete', 'beto', 'son'],
    'bahu': ['bahu', 'bahuriya'],
    'damaad': ['damaad', 'damad', 'jamai', 'jamaai'],
    'pati': ['pati', 'husband'],
    'patni': ['patni', 'wife', 'gharwali'],
    'bhai': ['bhai', 'bhaiya', 'bhaiyya', 'brother'],
    'behen': ['behen', 'bahen', 'didi', 'sister'],
    'pota': ['pota', 'grandson'],
    'poti': ['poti', 'granddaughter'],
    'naati': ['naati', 'nati', 'nawasa'],
    'naatin': ['naatin', 'natin', 'nawasi'],
    'doctor': ['doctor', 'doctor sahab', 'daktar', 'dr'],
  };

  /// Words that are part of commands, never a contact on their own.
  static const Set<String> _commandWords = {
    'ko', 'se', 'ka', 'ke', 'ki', 'call', 'phone', 'video', 'message', 'msg', 'whatsapp',
    'bolo', 'bhejo', 'karo', 'lagao', 'photo', 'voice', 'mera', 'meri', 'mere', 'aur',
  };

  ContactMatchResult match(String transcript, List<Contact> contacts) {
    final words = _tokenize(transcript);
    if (words.isEmpty || contacts.isEmpty) return const ContactMatchResult([]);

    final candidates = <ContactMatch>[];
    for (final contact in contacts) {
      for (final phrase in _phrasesFor(contact)) {
        final found = _find(words, phrase.words);
        if (found != null) {
          candidates.add(ContactMatch(
            contact: contact,
            matchedText: words.sublist(found.start, found.end).map((w) => w.original).join(' '),
            startWord: found.start,
            endWord: found.end,
            kind: phrase.kind,
            score: found.score,
          ));
        }
      }
    }
    if (candidates.isEmpty) return const ContactMatchResult([]);

    candidates.sort(_compare);
    final top = candidates.first;
    // Keep every contact that is exactly as good as the best one (ambiguous case).
    final best = <ContactMatch>[];
    final seen = <int>{};
    for (final c in candidates) {
      if (_compare(c, top) == 0 && seen.add(c.contact.id)) best.add(c);
    }
    return ContactMatchResult(best);
  }

  // ---- internals --------------------------------------------------------------

  static int _compare(ContactMatch a, ContactMatch b) {
    if (a.wordCount != b.wordCount) return b.wordCount.compareTo(a.wordCount); // longer first
    final exactA = a.score == 1.0, exactB = b.score == 1.0;
    if (exactA != exactB) return exactA ? -1 : 1; // exact first
    final relA = a.kind == MatchKind.relation, relB = b.kind == MatchKind.relation;
    if (relA != relB) return relA ? 1 : -1; // name/alias before relation
    if (a.startWord != b.startWord) return a.startWord.compareTo(b.startWord); // earliest
    return b.score.compareTo(a.score);
  }

  List<_Phrase> _phrasesFor(Contact c) {
    final out = <_Phrase>[];
    void add(String text, MatchKind kind) {
      final ws = _tokenize(text).map((w) => w.norm).toList();
      if (ws.isEmpty || ws.length > maxWords) return;
      if (ws.length == 1 && _commandWords.contains(ws.first)) return;
      out.add(_Phrase(ws, kind));
    }

    add(c.name, MatchKind.name);
    for (final a in c.aliases) {
      add(a, MatchKind.alias);
    }
    final rel = c.relation?.toLowerCase().trim();
    if (rel != null && rel.isNotEmpty) {
      for (final w in relationWords[rel] ?? [rel]) {
        add(w, MatchKind.relation);
      }
    }
    return out;
  }

  _Found? _find(List<_Word> words, List<String> phrase) {
    final n = phrase.length;
    _Found? best;
    for (var i = 0; i + n <= words.length; i++) {
      var score = 1.0;
      var ok = true;
      for (var j = 0; j < n; j++) {
        final w = words[i + j].norm;
        if (_commandWords.contains(w) && w != phrase[j]) {
          ok = false;
          break;
        }
        final s = _wordScore(w, phrase[j]);
        if (s == 0) {
          ok = false;
          break;
        }
        if (s < score) score = s;
      }
      if (ok && (best == null || score > best.score)) best = _Found(i, i + n, score);
      if (best != null && best.score == 1.0) break;
    }
    return best;
  }

  double _wordScore(String a, String b) {
    if (a == b) return 1.0;
    if (a.length < 4 || b.length < 4) return 0;
    final sim = _similarity(a, b);
    return sim >= fuzzyThreshold ? sim : 0;
  }

  /// 1 - (Levenshtein distance / longer length).
  static double _similarity(String a, String b) {
    final m = a.length, n = b.length;
    var prev = List<int>.generate(n + 1, (j) => j);
    for (var i = 1; i <= m; i++) {
      final cur = List<int>.filled(n + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1, ins = cur[j - 1] + 1, sub = prev[j - 1] + cost;
        cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      prev = cur;
    }
    final longer = m > n ? m : n;
    return longer == 0 ? 1.0 : 1.0 - prev[n] / longer;
  }

  static final RegExp _edgePunct = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}\p{M}]+$', unicode: true);

  static List<_Word> _tokenize(String text) {
    final out = <_Word>[];
    for (final raw in text.trim().split(RegExp(r'\s+'))) {
      final cleaned = raw.replaceAll(_edgePunct, '');
      if (cleaned.isEmpty) continue;
      out.add(_Word(cleaned, cleaned.toLowerCase()));
    }
    return out;
  }
}

class _Word {
  final String original;
  final String norm;
  const _Word(this.original, this.norm);
}

class _Phrase {
  final List<String> words;
  final MatchKind kind;
  const _Phrase(this.words, this.kind);
}

class _Found {
  final int start;
  final int end;
  final double score;
  const _Found(this.start, this.end, this.score);
}
