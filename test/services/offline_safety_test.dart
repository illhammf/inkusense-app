import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/constants/app_constants.dart';
import 'package:inkusense/models/riwayat_model.dart';
import 'package:inkusense/services/backend_status.dart';
import 'package:inkusense/services/child_gate.dart';
import 'package:inkusense/services/profile_service.dart';
import 'package:inkusense/services/riwayat_service.dart';
import 'package:inkusense/services/simbolku_service.dart';
import 'package:inkusense/services/supabase_service.dart';
import 'package:inkusense/services/tutorial_isyarat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    BackendStatus.isSupabaseAvailable = false;
    SharedPreferences.setMockInitialValues({});
  });

  test('AppConstants aman dibaca walau dotenv belum dimuat', () {
    dotenv.clean();

    expect(AppConstants.supabaseUrl, isEmpty);
    expect(AppConstants.supabaseAnonKey, isEmpty);
    expect(AppConstants.googleWebClientId, isEmpty);
    expect(AppConstants.googleIosClientId, isEmpty);
  });

  test('SupabaseService: client memberi error jelas, currentUser null', () {
    expect(() => SupabaseService().client, throwsStateError);
    expect(SupabaseService().currentUser, isNull);
  });

  test('RiwayatService tidak crash dan tidak mengaku tersimpan', () async {
    final service = RiwayatService();

    final load = await service.loadRiwayat();
    expect(load.status, RiwayatLoadStatus.backendUnavailable);
    expect(load.items, isEmpty);

    final saved = await service.saveEvent(
      kind: RiwayatKind.simbolKu,
      text: 'uji',
    );
    expect(saved.status, SaveStatus.backendUnavailable);
    expect(saved.isSaved, isFalse);

    final quiz = await service.saveQuizAttempt(
      correctAnswers: 1,
      totalQuestions: 2,
    );
    expect(quiz.isSaved, isFalse);

    await expectLater(
      service.deleteRiwayat(RiwayatModel(
        id: 'x',
        childId: 'c1',
        source: RiwayatSource.communicationEvents,
        fitur: 'SimbolKu',
        judul: 'uji',
        occurredAt: DateTime.utc(2026),
      )),
      throwsA(isA<RiwayatException>()),
    );
  });

  test('gerbang profil anak tidak mengunci pengguna saat offline', () async {
    expect(await ChildGate().decide(ChildGateMode.afterLogin), isA<GoHome>());
    expect(await ChildGate().decide(ChildGateMode.appStart), isA<GoHome>());
  });

  test('ProfileService mengembalikan data kosong', () async {
    final service = ProfileService();

    expect(await service.getProfile(), isNull);
    expect(service.getUserMetadata(), isEmpty);
    expect(await service.getKontakPendamping(), isEmpty);
    expect(service.getBergabungSejak(), '-');
    expect(service.getLastSignIn(), '-');
  });

  test('SimbolkuService memakai cache lokal', () async {
    SharedPreferences.setMockInitialValues({
      'simbolku_cache_data': jsonEncode([
        {'id': 1, 'title': 'Makan', 'category': 'Makan'},
      ]),
    });

    final simbols = await SimbolkuService().getSimbols();

    expect(simbols.map((s) => s.title), ['Makan']);
  });

  test('TutorialIsyaratService memakai cache lokal', () async {
    SharedPreferences.setMockInitialValues({
      'tutorial_isyaratku_cache_SIBI': jsonEncode([
        {'id': 1, 'tipe_isyarat': 'SIBI', 'judul': 'Abjad'},
      ]),
    });

    final tutorials = await TutorialIsyaratService().getTutorials('SIBI');

    expect(tutorials.map((t) => t.judul), ['Abjad']);
  });

  test('Supabase.instance hanya diakses lewat jalur yang terjaga', () {
    // splash_screen dan main.dart sudah dijaga BackendStatus.
    const allowed = {
      'lib/main.dart',
      'lib/screens/splash_screen.dart',
      'lib/services/supabase_service.dart',
    };

    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => file.readAsStringSync().contains('Supabase.instance'))
        .map((file) => file.path)
        .where((path) => !allowed.contains(path))
        .toList();

    expect(offenders, isEmpty);
  });
}
