import 'package:supabase_flutter/supabase_flutter.dart';

/// Google Sign-In dipanggil tanpa `GOOGLE_WEB_CLIENT_ID`.
class GoogleSignInNotConfigured implements Exception {
  const GoogleSignInNotConfigured();
}

const _generic = 'Autentikasi gagal. Silakan coba lagi.';

/// Pesan untuk pengguna. Detail dari server atau sistem tidak diteruskan.
String authErrorMessage(Object error) {
  if (error is StateError) {
    return 'Layanan autentikasi belum tersedia. '
        'Autentikasi memerlukan koneksi ke server.';
  }
  if (error is GoogleSignInNotConfigured) {
    return 'Masuk dengan Google belum dikonfigurasi.';
  }
  if (error is AuthRetryableFetchException) {
    return 'Tidak dapat terhubung ke server. '
        'Periksa koneksi internet lalu coba lagi.';
  }
  if (error is! AuthException) return _generic;

  if (error.statusCode == '429') {
    return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
  }

  return switch (error.code) {
    'invalid_credentials' => 'Email atau password salah.',
    'email_not_confirmed' =>
      'Email belum diverifikasi. Cek kotak masuk Anda.',
    'user_already_exists' || 'email_exists' =>
      'Pendaftaran tidak dapat diproses. '
          'Bila email ini sudah terdaftar, silakan masuk.',
    'weak_password' =>
      'Password terlalu lemah. Gunakan yang lebih panjang dan sulit ditebak.',
    'same_password' => 'Password baru harus berbeda dari password lama.',
    'reauthentication_needed' =>
      'Silakan keluar lalu masuk lagi sebelum mengubah password.',
    'over_request_rate_limit' || 'over_email_send_rate_limit' =>
      'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
    'anonymous_provider_disabled' => 'Masuk sebagai Tamu belum diaktifkan.',
    'email_provider_disabled' || 'signup_disabled' =>
      'Pendaftaran dengan email belum diaktifkan.',
    'provider_disabled' => 'Metode masuk ini belum diaktifkan.',
    _ => _generic,
  };
}
