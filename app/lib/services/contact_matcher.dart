import '../models/local_contact.dart';

class ContactMatch {
  const ContactMatch(this.contacts);
  final List<LocalContact> contacts;

  LocalContact? get unique => contacts.length == 1 ? contacts.single : null;
  bool get ambiguous => contacts.length > 1;
}

class ContactMatcher {
  ContactMatch match(String transcript, List<LocalContact> contacts) {
    final normalized = _clean(transcript);
    final found = <LocalContact>[];
    for (final contact in contacts) {
      final terms = <String>{contact.name, contact.relation, ...contact.aliases}
          .map(_clean)
          .where((term) => term.length >= 2);
      if (terms.any((term) => _hasPhrase(normalized, term))) found.add(contact);
    }
    return ContactMatch(found);
  }

  String _clean(String value) => value.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  bool _hasPhrase(String text, String phrase) {
    final escaped = RegExp.escape(phrase);
    return RegExp(r'(^|\s)' + escaped + r'(\s|$)').hasMatch(text);
  }
}
