class LocalContact {
  const LocalContact({
    required this.id,
    required this.name,
    required this.relation,
    required this.phoneE164,
    this.aliases = const [],
    this.role = 'family',
  });

  final String id;
  final String name;
  final String relation;
  final String phoneE164;
  final List<String> aliases;
  final String role;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'phone_e164': phoneE164,
        'aliases': aliases,
        'role': role,
      };

  factory LocalContact.fromJson(Map<String, Object?> json) => LocalContact(
        id: json['id'] as String,
        name: json['name'] as String,
        relation: json['relation'] as String? ?? '',
        phoneE164: json['phone_e164'] as String,
        aliases: (json['aliases'] as List<Object?>? ?? const []).whereType<String>().toList(),
        role: json['role'] as String? ?? 'family',
      );

  /// Only non-sensitive match context is sent to the rules API.
  Map<String, Object?> toApiContext() => {
        'id': id,
        'name': name,
        'relation': relation,
      };
}

class SaathiProfile {
  const SaathiProfile({
    required this.name,
    required this.age,
    required this.language,
    required this.contacts,
  });

  final String name;
  final int age;
  final String language;
  final List<LocalContact> contacts;

  Map<String, Object?> toJson() => {
        'name': name,
        'age': age,
        'language': language,
        'contacts': contacts.map((contact) => contact.toJson()).toList(),
      };

  factory SaathiProfile.fromJson(Map<String, Object?> json) => SaathiProfile(
        name: json['name'] as String,
        age: json['age'] as int,
        language: json['language'] as String? ?? 'hinglish',
        contacts: (json['contacts'] as List<Object?>? ?? const [])
            .whereType<Map<String, Object?>>()
            .map(LocalContact.fromJson)
            .toList(),
      );
}
