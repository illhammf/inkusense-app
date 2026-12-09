
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend_status.dart';

class SupabaseService {
  static final SupabaseService _instance =
      SupabaseService._internal();

  factory SupabaseService() => _instance;

  SupabaseService._internal();

  // Supabase hanya diakses ketika backend tersedia
  SupabaseClient get client {
    if (!BackendStatus.isSupabaseAvailable) {
      throw StateError(
        'Layanan autentikasi belum tersedia. '
        'Konfigurasi Supabase belum diatur.',
      );
    }

    return Supabase.instance.client;
  }

  // Mendapatkan pengguna yang sedang login
  User? get currentUser => client.auth.currentUser;

  // Stream status autentikasi
  Stream<AuthState> get authStateChanges =>
      client.auth.onAuthStateChange;
}
