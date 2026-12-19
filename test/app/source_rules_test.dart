import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Aturan 03C-4a yang paling mudah dijaga dengan membaca kode sumber:
/// layar fitur yang memakai plugin (TTS, mikrofon, kamera) tidak dapat dibuka
/// di `flutter test`.
void main() {
  final sources = {
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')))
      file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
  };

  List<String> filesMatching(Pattern pattern) => [
        for (final entry in sources.entries)
          if (entry.value.contains(pattern)) entry.key,
      ];

  test('tidak ada lagi akses ke tabel riwayat_* (B2)', () {
    // Tabel lama (sebelum 03C), dari kode di commit sebelum tahap ini.
    final oldTables = RegExp(
      r"""['"]riwayat_(aktivitas|captionku|ekspresiku|ingatku|isyaratku|"""
      r"""jadwalku|simbolku)['"]""",
    );
    expect(filesMatching(oldTables), isEmpty);
    expect(filesMatching(RegExp(r"from\('riwayat_")), isEmpty);
    for (final old in [
      'addRiwayat',
      'getAllRiwayat',
      'getRiwayatByFitur',
      'clearAllRiwayat',
    ]) {
      expect(filesMatching(old), isEmpty, reason: old);
    }
  });

  test('JadwalKu tidak lagi mencatat "Menambah Jadwal" ke riwayat (B5)', () {
    final jadwal = sources['lib/screens/jadwalku_screen.dart']!;
    expect(jadwal, isNot(contains('RiwayatService')));
    expect(jadwal, isNot(contains('Menambah Jadwal')));
  });

  test('tabel riwayat dan profil anak hanya diakses lewat service-nya', () {
    expect(filesMatching("'communication_events'"),
        ['lib/models/riwayat_model.dart']);
    expect(filesMatching("'quiz_attempts'"), ['lib/models/riwayat_model.dart']);
    expect(filesMatching("'child_profiles'"),
        ['lib/services/child_profile_service.dart']);
    expect(filesMatching("'create_child_profile'"),
        ['lib/services/child_profile_service.dart']);
  });

  test('payload riwayat tidak mengirim created_at atau recorded_by (B8)', () {
    final service = sources['lib/services/riwayat_service.dart']!;
    expect(service, isNot(contains("'created_at'")));
    expect(service, isNot(contains("'recorded_by'")));
  });

  test('profiles tidak pernah di-insert dari aplikasi (C1)', () {
    expect(
      filesMatching(RegExp(r"from\('profiles'\)\s*\.(insert|upsert)")),
      isEmpty,
    );
  });

  test('tombol simpan fitur nonaktif selama menyimpan (koreksi 6)', () {
    const rules = {
      'lib/screens/ekspresiku_screen.dart': '_isSaving ? null : _onSimpan',
      'lib/screens/captionku_screen.dart': '_isSaving ? null : _onSimpan',
      'lib/pages/simbolku_page.dart': '_isSaving ? null : _simpanKeHistori',
      'lib/features/isyaratku/screens/isyaratku_screen.dart':
          'provider.isSaving',
    };
    for (final rule in rules.entries) {
      expect(sources[rule.key], contains(rule.value), reason: rule.key);
    }
  });

  test('fitur menyimpan lewat RiwayatService dengan pesan hasil nyata', () {
    for (final path in [
      'lib/screens/ekspresiku_screen.dart',
      'lib/screens/captionku_screen.dart',
      'lib/pages/simbolku_page.dart',
      'lib/features/isyaratku/screens/isyaratku_screen.dart',
      'lib/features/ingatku/presentation/screens/result_screen.dart',
    ]) {
      final source = sources[path]!;
      expect(source, contains('showRiwayatSaveResult'), reason: path);
      expect(source, isNot(contains('berhasil disimpan ke Riwayat')),
          reason: path);
    }
  });
}
