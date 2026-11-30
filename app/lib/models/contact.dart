/// A contact saved on the phone (local database). Never sent to the backend.
enum ContactTier { family, regular, phoneBook }

class Contact {
  final int id;
  final String name; // as the family typed it, e.g. "Priya", "Sharma ji"
  final String? relation; // relation key, e.g. "beti", "beta", "doctor" (see relationWords)
  final List<String> aliases; // other names the elder uses, e.g. ["guddu"]
  final String phoneE164; // e.g. "+919876543210"
  final ContactTier tier;
  final bool isMoneyGuardian;

  const Contact({
    required this.id,
    required this.name,
    required this.phoneE164,
    this.relation,
    this.aliases = const [],
    this.tier = ContactTier.regular,
    this.isMoneyGuardian = false,
  });
}
