import 'dart:math';

final Random _random = Random.secure();

/// UUID versi 4 (acak) untuk id yang dibuat di klien.
///
/// Riwayat memakai id dari klien supaya pengiriman ulang data yang sama
/// tidak membuat baris dobel (`DATABASE_IMPLEMENTATION_PLAN.md`, aturan 03C-4).
String newUuidV4() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // versi 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // varian RFC 4122
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
