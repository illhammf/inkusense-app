import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import 'backend_status.dart';
import 'supabase_service.dart';

enum ChildProfileError {
  backendUnavailable,
  notSignedIn,
  guest,
  invalidName,
  limitReached,

  /// Koneksi putus atau waktu habis. Untuk pembuatan profil, hasilnya tidak
  /// pasti: server mungkin sudah menyimpan anak itu.
  connection,
  rejected,
  unknown,
}

class ChildProfileException implements Exception {
  final ChildProfileError kind;
  final String message;

  const ChildProfileException(this.kind, this.message);

  @override
  String toString() => message;
}

/// Membaca `child_profiles` dan membuat anak lewat RPC `create_child_profile`.
class ChildProfileService {
  static final ChildProfileService _instance = ChildProfileService._internal();
  factory ChildProfileService() => _instance;
  ChildProfileService._internal();

  static const int maxNameLength = 60;
  static const Duration loadTimeout = Duration(seconds: 10);
  static const Duration createTimeout = Duration(seconds: 15);

  /// Pesan validasi nama panggilan, atau `null` bila valid. Panjang dihitung
  /// per karakter, sama dengan `char_length` di database.
  static String? validateName(String? raw) {
    final name = (raw ?? '').trim();
    if (name.isEmpty) return 'Nama panggilan tidak boleh kosong';
    if (name.runes.length > maxNameLength) {
      return 'Nama panggilan maksimal $maxNameLength karakter';
    }
    return null;
  }

  User _registeredUser() {
    if (!BackendStatus.isSupabaseAvailable) {
      throw const ChildProfileException(
        ChildProfileError.backendUnavailable,
        'Layanan belum tersedia. Profil anak tidak dapat dimuat.',
      );
    }
    final user = SupabaseService().currentUser;
    if (user == null) {
      throw const ChildProfileException(
        ChildProfileError.notSignedIn,
        'Silakan masuk terlebih dahulu.',
      );
    }
    if (user.isAnonymous) {
      throw const ChildProfileException(
        ChildProfileError.guest,
        'Profil anak hanya dapat dibuat dengan akun terdaftar.',
      );
    }
    return user;
  }

  /// Daftar anak yang dapat diakses akun ini, urut dari yang dibuat lebih dulu.
  /// Melempar [ChildProfileException] bila gagal.
  Future<List<ChildProfile>> listChildren() async {
    _registeredUser();
    try {
      final rows = await SupabaseService()
          .client
          .from('child_profiles')
          .select('id, display_name')
          .order('created_at', ascending: true)
          .retry(enabled: false, requestTimeout: loadTimeout);
      return (rows as List)
          .map((row) => ChildProfile.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw _map(e, loading: true);
    }
  }

  /// Membuat satu profil anak. **Tidak pernah diulang otomatis**: RPC ini tidak
  /// idempoten. Bila hasilnya [ChildProfileError.connection], pemanggil wajib
  /// memuat ulang daftar anak sebelum mengizinkan percobaan berikutnya.
  Future<ChildProfile> createChild(String rawName) async {
    _registeredUser();
    final problem = validateName(rawName);
    if (problem != null) {
      throw ChildProfileException(ChildProfileError.invalidName, problem);
    }
    final name = rawName.trim();
    try {
      final id = await SupabaseService()
          .client
          .rpc('create_child_profile', params: {'p_display_name': name})
          .retry(enabled: false, requestTimeout: createTimeout);
      if (id is! String || id.isEmpty) {
        throw const ChildProfileException(
          ChildProfileError.unknown,
          'Jawaban server tidak dikenali.',
        );
      }
      return ChildProfile(id: id, displayName: name);
    } catch (e) {
      throw _map(e, loading: false);
    }
  }

  ChildProfileException _map(Object e, {required bool loading}) {
    if (e is ChildProfileException) return e;
    if (e is PostgrestException) {
      if (e.code == 'P0001' && e.message.contains('Batas 10')) {
        return const ChildProfileException(
          ChildProfileError.limitReached,
          'Batas 10 profil anak per akun sudah tercapai.',
        );
      }
      if (e.code == '42501') {
        return const ChildProfileException(
          ChildProfileError.rejected,
          'Akun ini tidak diizinkan membuat profil anak.',
        );
      }
      if (e.code == '23514') {
        return const ChildProfileException(
          ChildProfileError.invalidName,
          'Nama panggilan tidak valid.',
        );
      }
      return ChildProfileException(
        ChildProfileError.unknown,
        loading
            ? 'Daftar profil anak gagal dimuat.'
            : 'Profil anak gagal dibuat. Coba lagi.',
      );
    }
    if (e is AuthException) {
      return const ChildProfileException(
        ChildProfileError.rejected,
        'Sesi berakhir. Silakan masuk kembali.',
      );
    }
    // Selain jawaban server: koneksi putus, waktu habis, dan sejenisnya.
    return ChildProfileException(
      ChildProfileError.connection,
      loading
          ? 'Daftar profil anak gagal dimuat. Periksa koneksi internet.'
          : 'Koneksi terputus saat membuat profil anak.',
    );
  }
}
