class IngatkuScoreModel {
  final String? id;
  final String userId;
  final int score;
  final int totalQuestions;
  final DateTime? createdAt;
  
  // Local Database Specific
  final int? localId;
  final bool isSynced;

  IngatkuScoreModel({
    this.id,
    required this.userId,
    required this.score,
    required this.totalQuestions,
    this.createdAt,
    this.localId,
    this.isSynced = false,
  });

  factory IngatkuScoreModel.fromJson(Map<String, dynamic> json) {
    return IngatkuScoreModel(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      score: json['score'] as int,
      totalQuestions: json['total_questions'] as int,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : null,
      localId: json['local_id'] as int?,
      isSynced: (json['is_synced'] == 1 || json['is_synced'] == true),
    );
  }

  Map<String, dynamic> toSupabaseJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'score': score,
      'total_questions': totalQuestions,
    };
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'user_id': userId,
      'score': score,
      'total_questions': totalQuestions,
      'created_at': createdAt?.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }
  
  IngatkuScoreModel copyWith({
    String? id,
    String? userId,
    int? score,
    int? totalQuestions,
    DateTime? createdAt,
    int? localId,
    bool? isSynced,
  }) {
    return IngatkuScoreModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      score: score ?? this.score,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      createdAt: createdAt ?? this.createdAt,
      localId: localId ?? this.localId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
