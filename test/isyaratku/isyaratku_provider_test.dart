import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/features/isyaratku/providers/isyaratku_provider.dart';
import 'package:inkusense/features/isyaratku/services/gesture_recognition_service.dart';
import 'package:inkusense/features/isyaratku/widgets/model_status_banner.dart';
import 'package:inkusense/services/backend_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Di `flutter test` pustaka native TFLite tidak ada, jadi pemuatan model
/// selalu gagal. Itu dipakai di sini untuk menguji jalur gagal.
Future<void> _untilSettled(IsyaratKuProvider provider) async {
  for (var i = 0; i < 200 && provider.modelStatus == ModelStatus.loading; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    BackendStatus.isSupabaseAvailable = false;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async => 1,
    );
    GestureRecognitionService().unloadModel();
  });

  group('model gagal dimuat (2)', () {
    test('status gagal dengan pesan yang menyebut mode', () async {
      final provider = IsyaratKuProvider();
      addTearDown(provider.dispose);

      await _untilSettled(provider);

      expect(provider.modelStatus, ModelStatus.failed);
      expect(provider.modelMessage, contains('SIBI'));
      expect(provider.modelMessage, contains('gagal dimuat'));
    });

    test('landmark saat model belum siap tidak diproses, pesan tetap ada',
        () async {
      final provider = IsyaratKuProvider();
      addTearDown(provider.dispose);
      await _untilSettled(provider);

      provider.processLandmarks(List.filled(63, 0.5));

      expect(provider.detectedLetter, '-');
      expect(provider.modelStatus, ModelStatus.failed);
      expect(provider.inferenceTimeNotifier.value, 0);
    });

    test('ganti mode cepat: status mengikuti mode terakhir (3)', () async {
      final provider = IsyaratKuProvider();
      addTearDown(provider.dispose);
      // Hasil pemuatan mode lama tidak boleh sempat tampil di layar.
      final failures = <String?>[];
      provider.addListener(() {
        if (provider.modelStatus == ModelStatus.failed) {
          failures.add(provider.modelMessage);
        }
      });

      provider
        ..setMode(false)
        ..setMode(true)
        ..setMode(false);
      expect(provider.modelStatus, ModelStatus.loading);
      await _untilSettled(provider);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(provider.isSibi, isFalse);
      expect(provider.modelMessage, contains('BISINDO'));
      expect(provider.modelMessage, isNot(contains('SIBI ')));
      expect(failures, isNotEmpty);
      expect(failures, everyElement(contains('Model BISINDO')));
    });

    test('Coba lagi memuat ulang model mode aktif', () async {
      final provider = IsyaratKuProvider();
      addTearDown(provider.dispose);
      await _untilSettled(provider);

      final retry = provider.retryModel();
      expect(provider.modelStatus, ModelStatus.loading);
      await retry;

      expect(provider.modelStatus, ModelStatus.failed);
    });
  });

  group('tidak memberi tahu listener setelah dispose (4)', () {
    test('keluar saat model masih dimuat', () async {
      final provider = IsyaratKuProvider();
      provider.dispose();

      // Pemuatan yang tertunda selesai setelah provider dibuang.
      await GestureRecognitionService()
          .loadModelForMode(SignLanguageMode.sibi);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });

    test('keluar saat riwayat sedang disimpan', () async {
      final provider = IsyaratKuProvider();
      await _untilSettled(provider);

      final saving = provider.saveToHistory();
      provider.dispose();

      await saving; // gagal di sini bila notifyListeners dipanggil lagi
    });

    test('ganti mode lalu keluar', () async {
      final provider = IsyaratKuProvider();
      await _untilSettled(provider);

      provider.setMode(false);
      provider.dispose();
      await GestureRecognitionService()
          .loadModelForMode(SignLanguageMode.bisindo);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
  });

  group('ModelStatusBanner', () {
    Future<void> pump(WidgetTester tester, Widget banner) =>
        tester.pumpWidget(MaterialApp(home: Scaffold(body: banner)));

    testWidgets('memuat: menampilkan mode yang sedang dimuat', (tester) async {
      await pump(
        tester,
        const ModelStatusBanner(status: ModelStatus.loading, modeName: 'SIBI'),
      );

      expect(find.text('Memuat model SIBI…'), findsOneWidget);
    });

    testWidgets('gagal: pesan jelas dan tombol Coba lagi', (tester) async {
      var retried = 0;
      await pump(
        tester,
        ModelStatusBanner(
          status: ModelStatus.failed,
          modeName: 'SIBI',
          message: 'Model SIBI gagal dimuat.',
          onRetry: () => retried++,
        ),
      );

      expect(find.text('Model SIBI gagal dimuat.'), findsOneWidget);
      await tester.tap(find.text('Coba lagi'));
      expect(retried, 1);
    });

    testWidgets('siap: tidak menampilkan apa pun', (tester) async {
      await pump(
        tester,
        const ModelStatusBanner(status: ModelStatus.ready, modeName: 'SIBI'),
      );

      expect(find.byType(Text), findsNothing);
    });
  });
}
