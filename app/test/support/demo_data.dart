import 'package:digital_saathi/models/local_contact.dart';

/// Fake demo family. Never put real numbers here.
const priya = LocalContact(
  id: 'c-priya',
  name: 'Priya',
  relation: 'beti',
  phoneE164: '+919876543210',
  aliases: ['bitiya'],
);
const rahul = LocalContact(
  id: 'c-rahul',
  name: 'Rahul',
  relation: 'beta',
  phoneE164: '+919812345678',
  role: 'authoritative',   // money decision person
);
const sharmaJi = LocalContact(
  id: 'c-sharma',
  name: 'Sharma ji',
  relation: 'padosi',
  phoneE164: '+919900112233',
  aliases: ['Sharma'],
);

const demoProfile = SaathiProfile(
  name: 'Kamla Devi',
  age: 68,
  language: 'hinglish',
  contacts: [priya, rahul, sharmaJi],
);
