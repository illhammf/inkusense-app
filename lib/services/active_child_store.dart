import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/child_profile.dart';

/// Anak aktif dan pilihan "Nanti saja", disimpan di perangkat **per akun**.
///
/// Kuncinya memuat id akun, jadi pilihan akun A tidak terbaca oleh akun B dan
/// tidak perlu dihapus saat logout.
class ActiveChildStore {
  const ActiveChildStore();

  static String activeKey(String userId) => 'active_child_$userId';
  static String skippedKey(String userId) => 'child_setup_skipped_$userId';

  Future<ChildProfile?> get(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(activeKey(userId));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic> && json['id'] is String) {
        return ChildProfile.fromJson(json);
      }
    } on FormatException {
      // Nilai rusak dianggap tidak ada.
    }
    await prefs.remove(activeKey(userId));
    return null;
  }

  /// Menyimpan anak aktif. Pilihan "Nanti saja" ikut dihapus karena akun ini
  /// sudah punya anak.
  Future<void> set(String userId, ChildProfile child) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(activeKey(userId), jsonEncode(child.toJson()));
    await prefs.remove(skippedKey(userId));
  }

  Future<void> clear(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(activeKey(userId));
  }

  Future<bool> isSetupSkipped(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(skippedKey(userId)) ?? false;
  }

  Future<void> setSetupSkipped(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(skippedKey(userId), true);
  }
}
