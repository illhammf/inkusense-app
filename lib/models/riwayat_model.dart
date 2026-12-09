/// Model untuk riwayat aktivitas dari seluruh fitur InkuSense
class RiwayatModel {
  final String? id;
  final String userId;
  final String fitur; // EkspresiKu, CaptionKu, IsyaratKu, IngatKu, SimbolKu, JadwalKu
  final String judul;
  final String? deskripsi;
  final Map<String, dynamic>? detail; // Data spesifik per fitur
  final String? status; // selesai, belum, aktif, dll
  final DateTime createdAt;

  RiwayatModel({
    this.id,
    required this.userId,
    required this.fitur,
    required this.judul,
    this.deskripsi,
    this.detail,
    this.status,
    required this.createdAt,
  });

  factory RiwayatModel.fromJson(Map<String, dynamic> json) {
    return RiwayatModel(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      fitur: json['fitur'] as String,
      judul: json['judul'] as String,
      deskripsi: json['deskripsi'] as String?,
      detail: json['detail'] as Map<String, dynamic>?,
      status: json['status'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'fitur': fitur,
      'judul': judul,
      'deskripsi': deskripsi,
      'detail': detail,
      'status': status,
    };
  }
}
