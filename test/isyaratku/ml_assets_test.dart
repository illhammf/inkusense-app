import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/features/isyaratku/services/gesture_recognition_service.dart';

/// Model IsyaratKu harus ikut dibundel. Flutter tidak menyertakan isi
/// subfolder dari entri folder seperti `assets/ml/`, jadi setiap file model
/// didaftarkan satu per satu di pubspec.yaml.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Set<String> bundled;

  setUpAll(() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    bundled = manifest.listAssets().toSet();
  });

  for (final mode in SignLanguageMode.values) {
    final name = mode.name.toUpperCase();

    group(name, () {
      final config = SignLanguageAssetConfig.getConfig(mode);

      test('punya konfigurasi aset', () {
        expect(config, isNotNull);
      });

      test('model, label, dan scaler terdaftar dan bisa dibaca dari bundle',
          () async {
        for (final path in [
          config!.modelPath,
          config.labelsPath,
          config.scalerPath,
        ]) {
          expect(bundled, contains(path), reason: '$path tidak terdaftar');
          final data = await rootBundle.load(path);
          expect(data.lengthInBytes, greaterThan(0), reason: path);
        }
      });

      test('isi label dan scaler sesuai jumlah fitur mode ini', () async {
        final labels = (await rootBundle.loadString(config!.labelsPath))
            .split('\n')
            .where((line) => line.trim().isNotEmpty);
        expect(labels, isNotEmpty);

        final scaler = jsonDecode(await rootBundle.loadString(config.scalerPath))
            as Map<String, dynamic>;
        expect(scaler['data_min'], hasLength(config.expectedFeatures));
        expect(scaler['data_max'], hasLength(config.expectedFeatures));
      });
    });
  }

  test('hand_landmarker.task tidak ikut dibundel Flutter', () {
    // Plugin hand_landmarker memuat modelnya sendiri dari
    // plugins/hand_landmarker/android/src/main/assets/hand_landmarker.task.
    expect(bundled.where((a) => a.endsWith('hand_landmarker.task')), isEmpty);
    expect(
      File('plugins/hand_landmarker/android/src/main/assets/hand_landmarker.task')
          .existsSync(),
      isTrue,
    );
  });
}
