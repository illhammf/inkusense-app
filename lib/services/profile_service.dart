import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';
import '../models/kontak_pendamping_model.dart';

/// Gagal memperbarui baris `profiles` di server. [message] siap ditampilkan.
class ProfileUpdateException implements Exception {
  final String message;
  const ProfileUpdateException(this.message);

  @override
  String toString() => message;
}

/// Hapus akun belum tersedia sampai penghapusan sisi server (03C-5) siap.
class AccountDeletionUnavailableException implements Exception {
  static const String defaultMessage =
      'Hapus akun belum tersedia. Penghapusan akun beserta seluruh data anak '
      'sedang disiapkan di server agar tuntas dan aman. Akun dan data Anda '
      'tidak diubah, dan Anda tetap masuk. Bila akun perlu dihapus sekarang, '
      'hubungi admin InkuSense.';

  final String message;
  const AccountDeletionUnavailableException([this.message = defaultMessage]);

  @override
  String toString() => message;
}

/// Service untuk mengelola data profil pengguna dan kontak pendamping
/// Terhubung langsung ke Supabase backend
class ProfileService {
  // Singleton pattern
  static final ProfileService _instance = ProfileService._internal();
  factory ProfileService() => _instance;
  ProfileService._internal();

  SupabaseClient get _client => SupabaseService().client;

  // ==========================================
  // USER PROFILE
  // ==========================================

  /// Mendapatkan user yang sedang login
  User? get currentUser => SupabaseService().currentUser;

  /// Mendapatkan data profil dari tabel 'profiles' di Supabase
  Future<Map<String, dynamic>?> getProfile() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final response = await _client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      return response;
    } catch (e) {
      // Jika tabel profiles belum ada, fallback ke user metadata
      return null;
    }
  }

  /// Mendapatkan data user dari auth metadata (fallback)
  Map<String, dynamic> getUserMetadata() {
    final user = currentUser;
    if (user == null) return {};
    
    String p = user.phone ?? '';
    if (p.isEmpty) {
      p = user.userMetadata?['phone']?.toString() ?? '';
    }

    return {
      'full_name': user.userMetadata?['full_name']?.toString() ?? '',
      'email': user.email ?? '',
      'phone': p,
      'avatar_url': user.userMetadata?['avatar_url']?.toString() ?? '',
      'created_at': user.createdAt,
      'last_sign_in_at': user.lastSignInAt,
    };
  }

  /// Update profil pengguna di auth metadata, lalu kolom `full_name` dan
  /// `phone` di tabel `profiles`.
  ///
  /// Hanya UPDATE: baris `profiles` dibuat trigger server saat daftar, dan
  /// email tidak disimpan di `profiles` (sumbernya auth.users). Gagal di
  /// tabel dilaporkan sebagai [ProfileUpdateException].
  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? avatarUrl,
  }) async {
    final Map<String, dynamic> data = {};
    if (fullName != null) data['full_name'] = fullName;
    if (phone != null) data['phone'] = phone;
    if (avatarUrl != null) data['avatar_url'] = avatarUrl;

    if (data.isEmpty) return;

    await _client.auth.updateUser(UserAttributes(data: data));
    await _client.auth.refreshSession(); // agar perubahan profil & no hp tersinkron

    final user = currentUser;
    // Tamu tidak punya baris profiles.
    if (user == null || user.isAnonymous) return;

    final profileData = <String, dynamic>{
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
    };
    if (profileData.isEmpty) return;

    final List<dynamic> updated;
    try {
      updated = await _client
          .from('profiles')
          .update(profileData)
          .eq('id', user.id)
          .select('id');
    } on PostgrestException {
      throw const ProfileUpdateException(
        'Data profil di server ditolak. Periksa panjang nama (maks. 120) '
        'dan nomor HP (maks. 30), lalu coba lagi.',
      );
    } catch (_) {
      throw const ProfileUpdateException(
        'Data profil di server belum diperbarui. Periksa koneksi internet, '
        'lalu coba lagi.',
      );
    }
    if (updated.isEmpty) {
      throw const ProfileUpdateException(
        'Data profil akun ini tidak ditemukan di server, jadi belum '
        'diperbarui. Silakan hubungi admin InkuSense.',
      );
    }
  }

  /// Update email pengguna
  Future<void> updateEmail(String newEmail) async {
    await _client.auth.updateUser(UserAttributes(email: newEmail));
  }

  /// Update password pengguna
  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  // ==========================================
  // KONTAK PENDAMPING
  // ==========================================

  /// Mendapatkan semua kontak pendamping untuk user saat ini
  Future<List<KontakPendampingModel>> getKontakPendamping() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final response = await _client
          .from('kontak_pendamping')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: true);

      return (response as List)
          .map((json) => KontakPendampingModel.fromJson(json))
          .toList();
    } catch (e) {
      // Tabel belum ada atau error lainnya
      return [];
    }
  }

  /// Menambahkan kontak pendamping baru
  Future<KontakPendampingModel?> addKontakPendamping({
    required String nama,
    required String nomorTelepon,
    required String hubungan,
  }) async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final response = await _client
          .from('kontak_pendamping')
          .insert({
            'user_id': user.id,
            'nama': nama,
            'nomor_telepon': nomorTelepon,
            'hubungan': hubungan,
          })
          .select()
          .single();

      return KontakPendampingModel.fromJson(response);
    } catch (e) {
      throw Exception('Gagal menambahkan kontak: $e');
    }
  }

  /// Mengubah kontak pendamping
  Future<void> updateKontakPendamping({
    required String id,
    required String nama,
    required String nomorTelepon,
    required String hubungan,
  }) async {
    try {
      await _client
          .from('kontak_pendamping')
          .update({
            'nama': nama,
            'nomor_telepon': nomorTelepon,
            'hubungan': hubungan,
          })
          .eq('id', id);
    } catch (e) {
      throw Exception('Gagal mengubah kontak: $e');
    }
  }

  /// Menghapus kontak pendamping
  Future<void> deleteKontakPendamping(String id) async {
    try {
      await _client.from('kontak_pendamping').delete().eq('id', id);
    } catch (e) {
      throw Exception('Gagal menghapus kontak: $e');
    }
  }

  // ==========================================
  // KEAMANAN AKUN
  // ==========================================

  /// Logout dari semua perangkat
  Future<void> signOutAllDevices() async {
    await _client.auth.signOut(scope: SignOutScope.global);
  }

  /// Hapus akun pengguna.
  ///
  /// Belum tersedia: penghapusan harus terjadi seluruhnya di server (tahap
  /// 03C-5). Sampai saat itu tidak ada data yang dihapus, tidak ada
  /// permintaan jaringan, dan pengguna tetap masuk.
  Future<void> deleteAccount() async {
    throw const AccountDeletionUnavailableException();
  }

  // ==========================================
  // AKTIVITAS AKUN
  // ==========================================

  /// Mendapatkan tanggal bergabung
  String getBergabungSejak() {
    final user = currentUser;
    if (user == null) return '-';
    
    try {
      final date = DateTime.parse(user.createdAt);
      return _formatTanggal(date);
    } catch (_) {
      return '-';
    }
  }

  /// Mendapatkan waktu login terakhir
  String getLastSignIn() {
    final user = currentUser;
    if (user == null) return '-';
    
    final lastSignIn = user.lastSignInAt;
    if (lastSignIn == null) return '-';
    
    try {
      final date = DateTime.parse(lastSignIn);
      return _formatTanggalWaktu(date);
    } catch (_) {
      return '-';
    }
  }

  /// Format tanggal: "1 Januari 2025"
  String _formatTanggal(DateTime date) {
    const months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return '${date.day} ${months[date.month]} ${date.year}';
  }

  /// Format tanggal + waktu: "1 Januari 2025, 08:30"
  String _formatTanggalWaktu(DateTime date) {
    final tanggal = _formatTanggal(date);
    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');
    return '$tanggal, $jam:$menit';
  }
}
