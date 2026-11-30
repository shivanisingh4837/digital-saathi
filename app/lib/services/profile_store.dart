import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_contact.dart';

class ProfileStore {
  static const _profileKey = 'digital_saathi.round2.profile';
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<SaathiProfile?> load() async {
    final encoded = await _preferences.getString(_profileKey);
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return SaathiProfile.fromJson(jsonDecode(encoded) as Map<String, Object?>);
    } on Object {
      await _preferences.remove(_profileKey);
      return null;
    }
  }

  Future<void> save(SaathiProfile profile) =>
      _preferences.setString(_profileKey, jsonEncode(profile.toJson()));

  Future<void> clear() => _preferences.remove(_profileKey);
}
