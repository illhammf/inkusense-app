import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';
import '../models/riwayat_model.dart';

/// Service untuk mengelola riwayat aktivitas pengguna
/// Mengambil data dari tabel riwayat yang sudah dipisah per fitur di Supabase
class RiwayatService {
  static final RiwayatService _instance = RiwayatService._internal();
  factory RiwayatService() => _instance;
  RiwayatService._internal();

  SupabaseClient get _client => SupabaseService().client;

  String? get _userId => SupabaseService().currentUser?.id;

  /// Mengambil semua riwayat aktivitas dari berbagai tabel dan menggabungkannya
  Future<List<RiwayatModel>> getAllRiwayat() async {
    if (_userId == null) return [];
    try {
      final results = await Future.wait([
        _getEkspresiKu(),
        _getCaptionKu(),
        _getIsyaratKu(),
        _getSimbolKu(),
        _getIngatKu(),
        _getJadwalKu(),
      ]);
      
      final allData = results.expand((x) => x).toList();
      // Urutkan dari yang terbaru
      allData.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return allData;
    } catch (e) {
      return [];
    }
  }

  /// Mengambil riwayat berdasarkan fitur tertentu
  Future<List<RiwayatModel>> getRiwayatByFitur(String fitur) async {
    if (_userId == null) return [];
    try {
      switch (fitur) {
        case 'EkspresiKu':
          return await _getEkspresiKu();
        case 'CaptionKu':
          return await _getCaptionKu();
        case 'IsyaratKu':
          return await _getIsyaratKu();
        case 'SimbolKu':
          return await _getSimbolKu();
        case 'IngatKu':
          return await _getIngatKu();
        case 'JadwalKu':
          return await _getJadwalKu();
        default:
          return [];
      }
    } catch (e) {
      return [];
    }
  }

  /// Menambahkan riwayat aktivitas baru ke tabel yang sesuai
  Future<RiwayatModel?> addRiwayat({
    required String fitur,
    required String judul,
    String? deskripsi,
    Map<String, dynamic>? detail,
    String? status,
  }) async {
    final user = SupabaseService().currentUser;
    if (user == null || user.isAnonymous) return null;
    
    try {
      Map<String, dynamic> response;
      String tableName;
      Map<String, dynamic> insertData = {
        'user_id': _userId,
      };

      // Tentukan tabel dan pemetaan data berdasarkan fitur
      // UI lama sebagian besar menyimpan teks utama di dalam 'deskripsi'
      switch (fitur) {
        case 'EkspresiKu':
          tableName = 'riwayat_ekspresiku';
          insertData['emosi_terdeteksi'] = deskripsi ?? '-'; 
          insertData['skor_keyakinan'] = 0;
          break;
        case 'CaptionKu':
          tableName = 'riwayat_captionku';
          insertData['teks_hasil'] = deskripsi ?? '-';
          insertData['durasi_audio'] = 0;
          break;
        case 'IsyaratKu':
          tableName = 'riwayat_isyaratku';
          insertData['kata_isyarat'] = deskripsi ?? '-';
          insertData['status_berhasil'] = status?.toLowerCase() == 'selesai';
          break;
        case 'SimbolKu':
          tableName = 'riwayat_simbolku';
          insertData['kalimat_disusun'] = deskripsi ?? '-';
          insertData['suara_diputar'] = true;
          break;
        case 'IngatKu':
          tableName = 'riwayat_ingatku';
          // Deskripsi dari UI biasanya "Mendapatkan skor 100 (Skala 100)"
          int extractedScore = 0;
          if (deskripsi != null && deskripsi.contains('skor ')) {
             final match = RegExp(r'skor (\d+)').firstMatch(deskripsi);
             if (match != null) extractedScore = int.tryParse(match.group(1) ?? '0') ?? 0;
          }
          insertData['score'] = extractedScore;
          insertData['total_questions'] = 0;
          break;
        case 'JadwalKu':
          tableName = 'riwayat_jadwalku';
          insertData['judul_kegiatan'] = judul;
          insertData['deskripsi'] = deskripsi ?? '-';
          insertData['is_completed'] = status?.toLowerCase() == 'selesai';
          break;
        default:
          tableName = 'riwayat_aktivitas';
          insertData = {
            'user_id': _userId,
            'fitur': fitur,
            'judul': judul,
            'deskripsi': deskripsi,
            'detail': detail,
            'status': status,
          };
          break;
      }

      response = await _client.from(tableName).insert(insertData).select().single();
      
      // Batasi maksimal 50 riwayat per fitur untuk user ini
      await _enforceHistoryLimit(tableName, _userId!);

      // Mapping respons kembali ke bentuk seragam RiwayatModel untuk UI
      return _mapToUnifiedModel(tableName, response, fitur: fitur, judul: judul, deskripsi: deskripsi, status: status);
    } catch (e) {
      return null;
    }
  }

  /// Menghapus riwayat berdasarkan fitur dan ID-nya
  Future<void> deleteRiwayat(String id, {String? fitur}) async {
    if (fitur == null) {
      // Jika fitur tidak disuplai (dari UI yang belum update modelnya)
      // Kita mungkin perlu mencoba menghapus di semua tabel jika id formatnya unik UUID
      await Future.wait([
        _client.from('riwayat_ekspresiku').delete().eq('id', id).catchError((_) => null),
        _client.from('riwayat_captionku').delete().eq('id', id).catchError((_) => null),
        _client.from('riwayat_isyaratku').delete().eq('id', id).catchError((_) => null),
        _client.from('riwayat_simbolku').delete().eq('id', id).catchError((_) => null),
        _client.from('riwayat_ingatku').delete().eq('id', id).catchError((_) => null),
        _client.from('riwayat_jadwalku').delete().eq('id', id).catchError((_) => null),
      ]);
      return;
    }

    try {
      String tableName;
      switch (fitur) {
        case 'EkspresiKu': tableName = 'riwayat_ekspresiku'; break;
        case 'CaptionKu': tableName = 'riwayat_captionku'; break;
        case 'IsyaratKu': tableName = 'riwayat_isyaratku'; break;
        case 'SimbolKu': tableName = 'riwayat_simbolku'; break;
        case 'IngatKu': tableName = 'riwayat_ingatku'; break;
        case 'JadwalKu': tableName = 'riwayat_jadwalku'; break;
        default: tableName = 'riwayat_aktivitas'; break;
      }
      await _client.from(tableName).delete().eq('id', id);
    } catch (e) {
      throw Exception('Gagal menghapus riwayat: $e');
    }
  }

  /// Menghapus semua riwayat pengguna di semua tabel
  Future<void> clearAllRiwayat() async {
    if (_userId == null) return;
    try {
      await Future.wait([
        _client.from('riwayat_ekspresiku').delete().eq('user_id', _userId!),
        _client.from('riwayat_captionku').delete().eq('user_id', _userId!),
        _client.from('riwayat_isyaratku').delete().eq('user_id', _userId!),
        _client.from('riwayat_simbolku').delete().eq('user_id', _userId!),
        _client.from('riwayat_ingatku').delete().eq('user_id', _userId!),
        _client.from('riwayat_jadwalku').delete().eq('user_id', _userId!),
      ]);
    } catch (e) {
      throw Exception('Gagal menghapus semua riwayat: $e');
    }
  }

  // ==========================================
  // FUNGSI HELPER UNTUK BATASAN 50 DATA
  // ==========================================
  Future<void> _enforceHistoryLimit(String tableName, String userId) async {
    try {
      // Ambil daftar ID riwayat diurutkan dari yang terbaru
      final response = await _client
          .from(tableName)
          .select('id')
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final List records = response as List;
      
      // Jika riwayat lebih dari 50, hapus sisanya (data terlama)
      if (records.length > 50) {
        final recordsToDelete = records.sublist(50);
        for (var record in recordsToDelete) {
          await _client.from(tableName).delete().eq('id', record['id']);
        }
      }
    } catch (e) {
      // Abaikan error penghapusan agar tidak mengganggu proses simpan utama
    }
  }

  // ==========================================
  // FUNGSI HELPER UNTUK AMBIL DATA PER TABEL
  // ==========================================

  Future<List<RiwayatModel>> _getEkspresiKu() async {
    final response = await _client.from('riwayat_ekspresiku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_ekspresiku', j)).toList();
  }

  Future<List<RiwayatModel>> _getCaptionKu() async {
    final response = await _client.from('riwayat_captionku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_captionku', j)).toList();
  }

  Future<List<RiwayatModel>> _getIsyaratKu() async {
    final response = await _client.from('riwayat_isyaratku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_isyaratku', j)).toList();
  }

  Future<List<RiwayatModel>> _getSimbolKu() async {
    final response = await _client.from('riwayat_simbolku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_simbolku', j)).toList();
  }

  Future<List<RiwayatModel>> _getIngatKu() async {
    final response = await _client.from('riwayat_ingatku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_ingatku', j)).toList();
  }

  Future<List<RiwayatModel>> _getJadwalKu() async {
    final response = await _client.from('riwayat_jadwalku').select().eq('user_id', _userId!);
    return (response as List).map((j) => _mapToUnifiedModel('riwayat_jadwalku', j)).toList();
  }

  /// Memetakan response spesifik tabel ke model RiwayatModel universal untuk UI
  RiwayatModel _mapToUnifiedModel(String table, Map<String, dynamic> data, {String? fitur, String? judul, String? deskripsi, String? status}) {
    // Jika masih format lama riwayat_aktivitas
    if (table == 'riwayat_aktivitas') return RiwayatModel.fromJson(data);

    String resolvedFitur = fitur ?? '';
    String resolvedJudul = judul ?? '';
    String? resolvedDeskripsi = deskripsi;
    String? resolvedStatus = status;
    Map<String, dynamic>? detail;

    if (table == 'riwayat_ekspresiku') {
      resolvedFitur = 'EkspresiKu';
      resolvedJudul = resolvedJudul.isEmpty ? 'Menghasilkan ucapan' : resolvedJudul;
      resolvedStatus = 'Selesai';
      resolvedDeskripsi = data['emosi_terdeteksi'];
    } else if (table == 'riwayat_captionku') {
      resolvedFitur = 'CaptionKu';
      resolvedJudul = resolvedJudul.isEmpty ? 'Mendengarkan caption' : resolvedJudul;
      resolvedStatus = 'Selesai';
      resolvedDeskripsi = data['teks_hasil'];
    } else if (table == 'riwayat_isyaratku') {
      resolvedFitur = 'IsyaratKu';
      resolvedJudul = resolvedJudul.isEmpty ? 'Latihan Isyarat' : resolvedJudul;
      bool berhasil = data['status_berhasil'] ?? false;
      resolvedStatus = berhasil ? 'Selesai' : 'Belum';
      resolvedDeskripsi = data['kata_isyarat'];
    } else if (table == 'riwayat_simbolku') {
      resolvedFitur = 'SimbolKu';
      resolvedJudul = resolvedJudul.isEmpty ? 'Menyusun kalimat simbol' : resolvedJudul;
      resolvedStatus = 'Selesai';
      resolvedDeskripsi = data['kalimat_disusun'];
    } else if (table == 'riwayat_ingatku') {
      resolvedFitur = 'IngatKu';
      resolvedJudul = resolvedJudul.isEmpty ? 'Menyelesaikan kuis' : resolvedJudul;
      resolvedStatus = 'Selesai';
      resolvedDeskripsi = 'Mendapatkan skor ${data['score']} (Skala 100)';
    } else if (table == 'riwayat_jadwalku') {
      resolvedFitur = 'JadwalKu';
      resolvedJudul = data['judul_kegiatan'] ?? (resolvedJudul.isEmpty ? 'Menambah Jadwal' : resolvedJudul);
      resolvedDeskripsi = data['deskripsi'] ?? resolvedDeskripsi;
      bool completed = data['is_completed'] ?? false;
      resolvedStatus = completed ? 'Selesai' : 'Belum';
    }

    return RiwayatModel(
      id: data['id'] as String?,
      userId: data['user_id'] as String,
      fitur: resolvedFitur,
      judul: resolvedJudul,
      deskripsi: resolvedDeskripsi,
      detail: detail,
      status: resolvedStatus,
      createdAt: data['created_at'] != null ? DateTime.parse(data['created_at'] as String) : DateTime.now(),
    );
  }
}
