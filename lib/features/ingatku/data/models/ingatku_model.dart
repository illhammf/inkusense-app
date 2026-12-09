import '../../domain/entities/ingatku_entity.dart';

class IngatkuModel extends IngatkuEntity {
  IngatkuModel({
    required super.id,
    required super.kategori,
    required super.namaObjek,
    required super.deskripsi,
    super.caraPenggunaan,
    required super.gambarUrl,
    required super.pertanyaan,
    required super.pilihanA,
    required super.pilihanB,
    required super.pilihanC,
    required super.pilihanD,
    required super.jawabanBenar,
  });

  factory IngatkuModel.fromJson(Map<String, dynamic> json) {
    return IngatkuModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      kategori: json['kategori'] ?? '',
      namaObjek: json['nama_objek'] ?? '',
      deskripsi: json['deskripsi'] ?? '',
      caraPenggunaan: json['cara_penggunaan'],
      gambarUrl: json['gambar_url'] ?? '',
      pertanyaan: json['pertanyaan'] ?? '',
      pilihanA: json['pilihan_a'] ?? '',
      pilihanB: json['pilihan_b'] ?? '',
      pilihanC: json['pilihan_c'] ?? '',
      pilihanD: json['pilihan_d'] ?? '',
      jawabanBenar: json['jawaban_benar'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kategori': kategori,
      'nama_objek': namaObjek,
      'deskripsi': deskripsi,
      'cara_penggunaan': caraPenggunaan,
      'gambar_url': gambarUrl,
      'pertanyaan': pertanyaan,
      'pilihan_a': pilihanA,
      'pilihan_b': pilihanB,
      'pilihan_c': pilihanC,
      'pilihan_d': pilihanD,
      'jawaban_benar': jawabanBenar,
    };
  }
}
