/// Model untuk kontak pendamping pengguna
class KontakPendampingModel {
  final String? id;
  final String userId;
  final String nama;
  final String nomorTelepon;
  final String hubungan; // Orang Tua, Wali, Guru, Saudara, Lainnya
  final DateTime? createdAt;

  KontakPendampingModel({
    this.id,
    required this.userId,
    required this.nama,
    required this.nomorTelepon,
    required this.hubungan,
    this.createdAt,
  });

  factory KontakPendampingModel.fromJson(Map<String, dynamic> json) {
    return KontakPendampingModel(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      nama: json['nama'] as String,
      nomorTelepon: json['nomor_telepon'] as String,
      hubungan: json['hubungan'] as String,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'nama': nama,
      'nomor_telepon': nomorTelepon,
      'hubungan': hubungan,
    };
  }

  KontakPendampingModel copyWith({
    String? id,
    String? userId,
    String? nama,
    String? nomorTelepon,
    String? hubungan,
    DateTime? createdAt,
  }) {
    return KontakPendampingModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      nama: nama ?? this.nama,
      nomorTelepon: nomorTelepon ?? this.nomorTelepon,
      hubungan: hubungan ?? this.hubungan,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
