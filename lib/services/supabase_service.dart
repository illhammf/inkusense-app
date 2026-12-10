import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend_status.dart';

typedef SupabaseInitializer = Future<void> Function(String url, String anonKey);

/// Satu-satunya pintu inisialisasi dan akses Supabase.
class SupabaseService {
  static final SupabaseService _instance =
      SupabaseService._internal();

  factory SupabaseService() => _instance;

  SupabaseService._internal();

  /// Menginisialisasi Supabase bila konfigurasinya valid.
  ///
  /// Tidak pernah melempar error: bila gagal, aplikasi tetap berjalan dalam
  /// mode offline. Nilai konfigurasi tidak pernah dicetak ke log.
  static Future<bool> initialize({
    required String url,
    required String anonKey,
    SupabaseInitializer initializer = _initializeSdk,
  }) async {
    if (BackendStatus.isSupabaseAvailable) return true;

    final cleanUrl = url.trim();
    final cleanKey = anonKey.trim();

    final problem = _configProblem(cleanUrl, cleanKey);
    if (problem != null) {
      debugPrint('Mode offline aktif: $problem');
      return false;
    }

    try {
      await initializer(cleanUrl, cleanKey);
      BackendStatus.isSupabaseAvailable = true;
      debugPrint('Supabase berhasil diinisialisasi.');
    } catch (e) {
      debugPrint(
        'Mode offline aktif: Supabase gagal diinisialisasi (${e.runtimeType}).',
      );
    }

    return BackendStatus.isSupabaseAvailable;
  }

  @visibleForTesting
  static void resetForTesting() {
    BackendStatus.isSupabaseAvailable = false;
  }

  static Future<void> _initializeSdk(String url, String anonKey) async {
    await Supabase.initialize(url: url, anonKey: anonKey);
  }

  static String? _configProblem(String url, String anonKey) {
    if (url.isEmpty || anonKey.isEmpty) {
      return 'konfigurasi Supabase belum diisi.';
    }

    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
    final uri = Uri.tryParse(url);
    final validUrl = uri != null &&
        uri.host.isNotEmpty &&
        (uri.isScheme('https') ||
            (uri.isScheme('http') && localHosts.contains(uri.host)));
    if (!validUrl) return 'format SUPABASE_URL tidak valid.';

    if (_isSecretKey(anonKey)) {
      return 'SUPABASE_ANON_KEY berisi secret/service_role key. '
          'Ganti dengan anon/publishable key.';
    }

    return null;
  }

  static bool _isSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;

    // Key lama berbentuk JWT dengan klaim "role".
    final parts = key.split('.');
    if (parts.length != 3) return false;

    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'service_role';
    } on FormatException {
      return false;
    }
  }

  /// Client Supabase, atau `null` bila backend tidak tersedia.
  SupabaseClient? get clientOrNull => BackendStatus.isSupabaseAvailable
      ? Supabase.instance.client
      : null;

  // Supabase hanya diakses ketika backend tersedia
  SupabaseClient get client =>
      clientOrNull ??
      (throw StateError(
        'Layanan autentikasi belum tersedia. '
        'Konfigurasi Supabase belum diatur.',
      ));

  // Mendapatkan pengguna yang sedang login
  User? get currentUser => clientOrNull?.auth.currentUser;

  // Stream status autentikasi
  Stream<AuthState> get authStateChanges =>
      client.auth.onAuthStateChange;
}
