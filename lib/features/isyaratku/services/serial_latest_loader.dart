import 'dart:async';

enum LoadOutcome {
  /// Selesai dan masih permintaan terakhir.
  loaded,

  /// Gagal (tugas mengembalikan `false` atau melempar error).
  failed,

  /// Digantikan permintaan yang lebih baru; hasilnya tidak dipakai.
  superseded,
}

/// Menjalankan pemuatan satu per satu, tidak pernah bersamaan, dan hanya
/// permintaan terakhir yang dipakai.
///
/// - Permintaan yang masih menunggu giliran dilewati bila sudah ada
///   permintaan yang lebih baru.
/// - Tugas yang sedang berjalan menerima `isCurrent`. Sebelum menyimpan
///   hasilnya, tugas wajib memeriksa `isCurrent()`; bila `false`, hasilnya
///   dibuang karena pengguna sudah memilih kunci lain.
class SerialLatestLoader<K> {
  Future<void> _tail = Future<void>.value();
  int _lastTicket = 0;
  K? _latest;

  /// Kunci permintaan terakhir.
  K? get latest => _latest;

  Future<LoadOutcome> run(
    K key,
    Future<bool> Function(bool Function() isCurrent) task,
  ) {
    final ticket = ++_lastTicket;
    _latest = key;
    bool isCurrent() => _latest == key;

    final result = _tail.then((_) async {
      if (ticket != _lastTicket) return LoadOutcome.superseded;
      bool ok;
      try {
        ok = await task(isCurrent);
      } catch (_) {
        ok = false;
      }
      if (!isCurrent()) return LoadOutcome.superseded;
      return ok ? LoadOutcome.loaded : LoadOutcome.failed;
    });
    _tail = result;
    return result;
  }
}
