class IngatkuEntity {
  final int id;
  final String kategori;
  final String namaObjek;
  final String deskripsi;
  final String? caraPenggunaan;
  final String gambarUrl;
  final String pertanyaan;
  final String pilihanA;
  final String pilihanB;
  final String pilihanC;
  final String pilihanD;
  final String jawabanBenar;

  IngatkuEntity({
    required this.id,
    required this.kategori,
    required this.namaObjek,
    required this.deskripsi,
    this.caraPenggunaan,
    required this.gambarUrl,
    required this.pertanyaan,
    required this.pilihanA,
    required this.pilihanB,
    required this.pilihanC,
    required this.pilihanD,
    required this.jawabanBenar,
  });

  List<String> get pilihanKuis => [pilihanA, pilihanB, pilihanC, pilihanD];
}
