import 'package:shared_preferences/shared_preferences.dart';

/// Data login yang boleh disimpan di perangkat: hanya email.
///
/// Password tidak pernah disimpan. Sesi dikelola sepenuhnya oleh Supabase SDK.
class AuthLocalStorage {
  static const _emailKey = 'saved_email';

  /// Key yang dipakai versi lama untuk menyimpan password sebagai teks biasa.
  static const _legacyPasswordKey = 'saved_password';

  /// Migrasi: menghapus password lama tanpa menyentuh data lain.
  static Future<void> removeLegacyPassword(SharedPreferences prefs) async {
    await prefs.remove(_legacyPasswordKey);
  }

  static String? savedEmail(SharedPreferences prefs) =>
      prefs.getString(_emailKey);

  static Future<void> saveEmail(SharedPreferences prefs, String email) async {
    await prefs.setString(_emailKey, email);
  }
}
