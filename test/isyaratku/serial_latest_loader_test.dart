import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/features/isyaratku/services/serial_latest_loader.dart';

/// Pemuat palsu: setiap pemuatan menunggu sampai dilepas oleh test.
class _FakeModelLoader {
  final loader = SerialLatestLoader<String>();
  final started = <String>[];
  final committed = <String>[];
  final _gates = <Completer<void>>[];
  int _running = 0;
  int maxRunning = 0;

  Future<LoadOutcome> request(String mode, {bool fails = false}) =>
      loader.run(mode, (isCurrent) async {
        started.add(mode);
        _running++;
        if (_running > maxRunning) maxRunning = _running;
        final gate = Completer<void>();
        _gates.add(gate);
        await gate.future;
        _running--;
        if (fails) throw StateError('aset tidak ada');
        if (!isCurrent()) return false; // dibuang, tidak disimpan
        committed.add(mode);
        return true;
      });

  /// Melepas pemuatan yang sedang berjalan.
  Future<void> releaseRunning() async {
    await pumpEventQueue();
    _gates.removeAt(0).complete();
    await pumpEventQueue();
  }
}

void main() {
  test('pemuatan tidak pernah berjalan bersamaan', () async {
    final fake = _FakeModelLoader();

    final first = fake.request('SIBI');
    await pumpEventQueue(); // ketukan berikutnya datang saat SIBI dimuat
    final second = fake.request('BISINDO');
    await pumpEventQueue();

    expect(fake.started, ['SIBI']);

    await fake.releaseRunning();
    expect(fake.started, ['SIBI', 'BISINDO']);
    await fake.releaseRunning();

    expect(await first, LoadOutcome.superseded);
    expect(await second, LoadOutcome.loaded);
    expect(fake.maxRunning, 1);
  });

  test('ganti mode cepat: mode terakhir yang menang', () async {
    final fake = _FakeModelLoader();

    final results = [fake.request('SIBI')];
    await pumpEventQueue(); // SIBI mulai dimuat
    results
      ..add(fake.request('BISINDO'))
      ..add(fake.request('SIBI'))
      ..add(fake.request('BISINDO'));
    await fake.releaseRunning(); // SIBI pertama selesai, tetapi sudah digantikan
    await fake.releaseRunning(); // BISINDO terakhir

    expect(fake.started, ['SIBI', 'BISINDO'], reason: 'pilihan antara dilewati');
    expect(fake.committed, ['BISINDO']);
    expect(await Future.wait(results), [
      LoadOutcome.superseded,
      LoadOutcome.superseded,
      LoadOutcome.superseded,
      LoadOutcome.loaded,
    ]);
    expect(fake.loader.latest, 'BISINDO');
  });

  test('kembali ke mode yang sedang dimuat: hasilnya tetap dipakai', () async {
    final fake = _FakeModelLoader();

    final sibi = fake.request('SIBI');
    await pumpEventQueue();
    fake.request('BISINDO');
    final sibiAgain = fake.request('SIBI');
    await fake.releaseRunning();
    await fake.releaseRunning(); // permintaan SIBI terakhir

    expect(fake.committed.first, 'SIBI');
    expect(fake.started, isNot(contains('BISINDO')));
    expect(await sibi, LoadOutcome.loaded);
    expect(await sibiAgain, LoadOutcome.loaded);
  });

  test('permintaan yang belum mulai dan sudah digantikan tidak dijalankan',
      () async {
    final fake = _FakeModelLoader();

    final sibi = fake.request('SIBI');
    final bisindo = fake.request('BISINDO');
    await fake.releaseRunning();

    expect(fake.started, ['BISINDO']);
    expect(await sibi, LoadOutcome.superseded);
    expect(await bisindo, LoadOutcome.loaded);
  });

  test('pemuatan yang gagal tidak menghentikan antrean', () async {
    final fake = _FakeModelLoader();

    final failed = fake.request('SIBI', fails: true);
    await fake.releaseRunning();
    expect(await failed, LoadOutcome.failed);

    final next = fake.request('SIBI');
    await fake.releaseRunning();
    expect(await next, LoadOutcome.loaded);
  });
}
