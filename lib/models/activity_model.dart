class ActivityModel {
  final String? id; // Nullable if local only before sync
  final String userId;
  final String judul;
  final DateTime waktuMulai;
  final DateTime waktuSelesai;
  final String? deskripsi;
  final bool isCompleted;
  final DateTime? createdAt;
  
  // Local Database Specific
  final int? localId; // SQLite auto-increment ID
  final bool isSynced; // Flag to indicate if it's synced with Supabase

  ActivityModel({
    this.id,
    required this.userId,
    required this.judul,
    required this.waktuMulai,
    required this.waktuSelesai,
    this.deskripsi,
    this.isCompleted = false,
    this.createdAt,
    this.localId,
    this.isSynced = false,
  });

  // Convert from Supabase/SQLite Map to Model
  factory ActivityModel.fromJson(Map<String, dynamic> json) {
    return ActivityModel(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      judul: json['judul'] as String,
      waktuMulai: DateTime.parse(json['waktu_mulai'] as String),
      waktuSelesai: DateTime.parse(json['waktu_selesai'] as String),
      deskripsi: json['deskripsi'] as String?,
      isCompleted: (json['is_completed'] as bool?) ?? false,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : null,
      localId: json['local_id'] as int?,
      isSynced: (json['is_synced'] == 1 || json['is_synced'] == true),
    );
  }

  // Convert to Supabase Map
  Map<String, dynamic> toSupabaseJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'judul': judul,
      'waktu_mulai': waktuMulai.toIso8601String(),
      'waktu_selesai': waktuSelesai.toIso8601String(),
      'deskripsi': deskripsi,
      'is_completed': isCompleted,
    };
  }

  // Convert to SQLite Map
  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'user_id': userId,
      'judul': judul,
      'waktu_mulai': waktuMulai.toIso8601String(),
      'waktu_selesai': waktuSelesai.toIso8601String(),
      'deskripsi': deskripsi,
      'is_completed': isCompleted ? 1 : 0,
      'created_at': createdAt?.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  ActivityModel copyWith({
    String? id,
    String? userId,
    String? judul,
    DateTime? waktuMulai,
    DateTime? waktuSelesai,
    String? deskripsi,
    bool? isCompleted,
    DateTime? createdAt,
    int? localId,
    bool? isSynced,
  }) {
    return ActivityModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      judul: judul ?? this.judul,
      waktuMulai: waktuMulai ?? this.waktuMulai,
      waktuSelesai: waktuSelesai ?? this.waktuSelesai,
      deskripsi: deskripsi ?? this.deskripsi,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      localId: localId ?? this.localId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
