import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';
import 'supabase_service.dart';
import '../models/kontak_pendamping_model.dart';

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

  /// Update profil pengguna di auth metadata
  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? avatarUrl,
  }) async {
    final Map<String, dynamic> data = {};
    if (fullName != null) data['full_name'] = fullName;
    if (phone != null) data['phone'] = phone;
    if (avatarUrl != null) data['avatar_url'] = avatarUrl;

    if (data.isNotEmpty) {
      await _client.auth.updateUser(UserAttributes(data: data));
      await _client.auth.refreshSession(); // <-- Tambahan agar perubahan profil & no hp tersinkron
      
      // Update juga tabel profiles di database
      try {
        final user = currentUser;
        if (user != null) {
          // Buat duplikat data untuk dikirim ke database
          final dbData = Map<String, dynamic>.from(data);
          
          // Hapus avatar_url karena tabel profiles di database user tidak memiliki kolom ini
          dbData.remove('avatar_url');
          
          // Tambahkan kolom wajib untuk database
          dbData['id'] = user.id;
          dbData['email'] = user.email;
          
          // Data untuk update (tanpa id dan email jika tidak perlu, tapi dbData aman)
          final updatePayload = Map<String, dynamic>.from(dbData);
          updatePayload.remove('id');
          updatePayload.remove('email');
          
          final updateRes = await _client.from('profiles').update(updatePayload).eq('id', user.id).select();
          if (updateRes.isEmpty) {
            await _client.from('profiles').insert(dbData);
          }
        }
      } catch (e) {
        // Melemparkan error ke UI jika gagal update DB (misalnya karena RLS Supabase)
        throw Exception('Gagal update database (cek kebijakan RLS di Supabase): $e');
      }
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

  /// Hapus akun pengguna
  /// Catatan: Memerlukan edge function atau RPC di Supabase 
  /// karena client-side tidak bisa delete user langsung
  Future<void> deleteAccount() async {
    final user = currentUser;
    if (user == null) return;
    
    try {
      // Hapus data terkait di tabel kontak_pendamping
      await _client.from('kontak_pendamping').delete().eq('user_id', user.id);
      
      // Panggil RPC untuk hapus akun (perlu setup di Supabase)
      await _client.rpc('delete_user_account');
    } catch (e) {
      // Jika RPC belum ada, signout saja
      try {
        await _client.auth.signOut(scope: SignOutScope.global);
      } on AuthException {
        // Sesi lokal sudah dihapus SDK; pesan di bawah yang perlu sampai ke UI.
      }
      throw Exception('Hapus akun memerlukan konfigurasi server. Silakan hubungi admin.');
    }

    // Akun sudah terhapus di server, jadi sesi di perangkat ini harus diakhiri.
    await AuthService().signOut();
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
