/// Profil anak (`child_profiles`). Sengaja hanya nama panggilan: tanpa usia,
/// diagnosis, atau foto (`DATABASE_DESIGN.md` 6.1, V-23).
class ChildProfile {
  final String id;
  final String displayName;

  const ChildProfile({required this.id, required this.displayName});

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        id: json['id'] as String,
        displayName: (json['display_name'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {'id': id, 'display_name': displayName};

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.id == id &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(id, displayName);
}
