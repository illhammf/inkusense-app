class TutorialIsyaratModel {
  final int id;
  final String tipeIsyarat;
  final String judul;
  final String? imageUrl;

  TutorialIsyaratModel({
    required this.id,
    required this.tipeIsyarat,
    required this.judul,
    this.imageUrl,
  });

  factory TutorialIsyaratModel.fromJson(Map<String, dynamic> json) {
    return TutorialIsyaratModel(
      id: json['id'] as int,
      tipeIsyarat: json['tipe_isyarat'] as String,
      judul: json['judul'] as String,
      imageUrl: json['image_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipe_isyarat': tipeIsyarat,
      'judul': judul,
      'image_url': imageUrl,
    };
  }
}
