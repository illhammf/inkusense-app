/// Tabel asal satu baris riwayat. Dipakai untuk menghapus di tabel yang benar.
enum RiwayatSource {
  communicationEvents('communication_events'),
  quizAttempts('quiz_attempts');

  final String table;
  const RiwayatSource(this.table);
}

/// Satu baris riwayat anak untuk layar Riwayat, dari `communication_events`
/// (SimbolKu, EkspresiKu, CaptionKu, IsyaratKu) atau `quiz_attempts` (IngatKu).
class RiwayatModel {
  final String id;
  final String childId;
  final RiwayatSource source;
  final String fitur; // EkspresiKu, CaptionKu, IsyaratKu, IngatKu, SimbolKu
  final String judul;
  final String? deskripsi;
  final Map<String, dynamic>? detail;
  final String? status;

  /// Waktu kejadian dalam zona waktu perangkat.
  final DateTime occurredAt;

  const RiwayatModel({
    required this.id,
    required this.childId,
    required this.source,
    required this.fitur,
    required this.judul,
    this.deskripsi,
    this.detail,
    this.status,
    required this.occurredAt,
  });
}
