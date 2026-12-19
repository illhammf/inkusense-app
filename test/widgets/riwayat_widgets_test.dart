import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/features/ingatku/presentation/screens/result_screen.dart';
import 'package:inkusense/features/isyaratku/widgets/action_buttons_row.dart';
import 'package:inkusense/models/child_profile.dart';
import 'package:inkusense/screens/pilih_anak_screen.dart';
import 'package:inkusense/screens/riwayat_screen.dart';
import 'package:inkusense/screens/welcome_profile_screen.dart';
import 'package:inkusense/services/active_child_store.dart';
import 'package:inkusense/services/riwayat_service.dart';
import 'package:inkusense/widgets/riwayat_save_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

const _ani = ChildProfile(id: 'c1', displayName: 'Ani');
const _store = ActiveChildStore();

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late FakeBackend server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeBackend();
    await startSupabase(server);
    await signInRegistered();
    await _store.set('u1', _ani);
  });

  tearDown(stopSupabase);

  void screenTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      usePhoneScreen(tester);
      await ignoringLayoutNoise(() async {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  group('layar Riwayat (B7)', () {
    Future<void> openRiwayat(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: RiwayatScreen()));
      await settle(tester);
    }

    screenTest('belum ada data: pesan kosong, bukan gagal', (tester) async {
      await openRiwayat(tester);

      expect(find.byKey(const ValueKey('riwayat_empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('riwayat_error')), findsNothing);
      expect(find.text('Riwayat Ani'), findsOneWidget);
    });

    screenTest('gagal memuat: pesan gagal dan tombol Coba lagi', (
      tester,
    ) async {
      server.riwayatOffline = true;
      await openRiwayat(tester);

      expect(find.text('Gagal memuat riwayat'), findsOneWidget);
      expect(find.byKey(const ValueKey('riwayat_empty')), findsNothing);
      expect(find.text('Belum ada riwayat aktivitas'), findsNothing);

      server.riwayatOffline = false;
      await tapAndSettle(tester, find.text('Coba lagi'));

      expect(find.byKey(const ValueKey('riwayat_empty')), findsOneWidget);
    });

    screenTest('data tampil dari kedua tabel, tanpa chip JadwalKu', (
      tester,
    ) async {
      server.events.add(eventRow('e1', 'c1', '2026-12-19T03:00:00Z',
          kind: 'speech_caption', text: 'Selamat pagi'));
      server.quizzes.add(quizRow('q1', 'c1', '2026-12-19T02:00:00Z',
          score: 67, total: 3));

      await openRiwayat(tester);

      expect(find.text('Selamat pagi'), findsOneWidget);
      expect(find.text('Skor 67 dari 100 (3 soal)'), findsOneWidget);
      expect(find.text('JadwalKu'), findsNothing);
      expect(find.byKey(const ValueKey('riwayat_truncated_banner')),
          findsNothing);
    });

    screenTest('lebih dari 200: "Menampilkan riwayat terbaru"', (
      tester,
    ) async {
      for (var i = 0; i < 201; i++) {
        final at = DateTime.utc(2026, 12, 1).add(Duration(minutes: i));
        server.events.add(eventRow('e$i', 'c1', at.toIso8601String()));
      }

      await openRiwayat(tester);

      expect(find.text('Menampilkan riwayat terbaru'), findsOneWidget);
    });

    screenTest('tanpa anak aktif: tombol memilih atau membuat profil anak', (
      tester,
    ) async {
      await _store.clear('u1');
      await openRiwayat(tester);

      expect(find.text('Belum ada profil anak aktif'), findsOneWidget);
      await tapAndSettle(tester, find.text('Pilih / buat profil anak'));

      // Belum ada anak: form buat profil langsung dibuka.
      expect(find.byType(WelcomeProfileScreen), findsOneWidget);
    });

    screenTest('tamu: penjelasan mode tamu', (tester) async {
      await signInGuest();
      await openRiwayat(tester);

      expect(find.text('Mode tamu'), findsOneWidget);
      expect(server.to('GET', 'communication_events'), isEmpty);
    });
  });

  group('tombol simpan kuis IngatKu (B3, B6)', () {
    Future<void> openButton(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(
            child: QuizSaveButton(correctAnswers: 2, totalQuestions: 3),
          ),
        ),
      ));
      await tester.pump();
    }

    final button = find.byKey(const ValueKey('quiz_save_button'));
    bool enabled(WidgetTester tester) =>
        tester.widget<ElevatedButton>(button).onPressed != null;

    screenTest('nonaktif selama menyimpan; sukses hanya setelah tersimpan', (
      tester,
    ) async {
      server.holdSave = Completer<void>();
      await openButton(tester);

      await tester.tap(button);
      await _flush(tester);
      expect(enabled(tester), isFalse);
      expect(find.text('Menyimpan…'), findsOneWidget);
      expect(find.textContaining('Tersimpan ke Riwayat'), findsNothing);

      await tester.tap(button, warnIfMissed: false);
      server.holdSave!.complete();
      await settle(tester);

      expect(server.to('POST', 'quiz_attempts'), hasLength(1));
      expect(server.quizzes.single['score'], 67);
      expect(find.text('Tersimpan ke Riwayat Ani.'), findsOneWidget);
      expect(find.text('Sudah Tersimpan'), findsOneWidget);
      expect(enabled(tester), isFalse);
    });

    screenTest('gagal: alasan jelas, coba lagi memakai id yang sama', (
      tester,
    ) async {
      server.saveNetworkFailures = 2;
      await openButton(tester);

      await tapAndSettle(tester, button);

      expect(find.textContaining('koneksi'), findsOneWidget);
      expect(find.textContaining('Tersimpan ke Riwayat'), findsNothing);
      expect(enabled(tester), isTrue);

      await tapAndSettle(tester, button);

      final ids = server
          .to('POST', 'quiz_attempts')
          .map((r) => r.jsonBody['id'])
          .toSet();
      expect(ids, hasLength(1));
      expect(server.quizzes, hasLength(1));
      expect(find.text('Sudah Tersimpan'), findsOneWidget);
    });

    screenTest('tamu: tidak tersimpan dengan alasan', (tester) async {
      await signInGuest();
      await openButton(tester);

      await tapAndSettle(tester, button);

      expect(find.textContaining('tamu'), findsOneWidget);
      expect(server.to('POST', 'quiz_attempts'), isEmpty);
    });
  });

  group('pesan hasil simpan (B6, koreksi 5)', () {
    Future<void> show(WidgetTester tester, SaveResult result) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showRiwayatSaveResult(context, result),
              child: const Text('simpan'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('simpan'));
      await tester.pumpAndSettle();
    }

    screenTest('tanpa anak aktif: tombol "Buat profil anak"', (tester) async {
      await _store.clear('u1');
      await show(tester, const SaveResult(SaveStatus.noActiveChild));

      expect(find.textContaining('belum ada profil anak aktif'), findsOneWidget);
      await tapAndSettle(tester, find.text('Buat profil anak'));

      // Pemilih anak terbuka, dan karena belum ada anak, form buat profil
      // langsung tampil di atasnya.
      expect(find.byType(PilihAnakScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(WelcomeProfileScreen), findsOneWidget);
    });

    screenTest('teks terlalu panjang: panjangnya disebut', (tester) async {
      await show(tester, const SaveResult(SaveStatus.tooLong, length: 6200));

      expect(find.textContaining('6200'), findsOneWidget);
      expect(find.textContaining('Tersimpan'), findsNothing);
    });
  });

  group('tombol simpan IsyaratKu (B4)', () {
    Future<void> openRow(WidgetTester tester, {required bool saving}) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(children: [
              ActionButtonsRow(
                onBackspace: () {},
                onSpace: () {},
                onClearAll: () {},
                isSaving: saving,
                onSaveHistory: saving ? null : () => setState(() => taps++),
              ),
              Text('ketuk $taps'),
            ]),
          ),
        ),
      ));
      await tester.tap(find.byKey(const ValueKey('isyarat_save_button')));
      await tester.pump();
    }

    screenTest('nonaktif selama menyimpan', (tester) async {
      await openRow(tester, saving: true);

      expect(find.text('Menyimpan…'), findsOneWidget);
      expect(find.text('ketuk 0'), findsOneWidget);
    });

    screenTest('aktif bila tidak sedang menyimpan', (tester) async {
      await openRow(tester, saving: false);

      expect(find.text('Simpan ke Histori'), findsOneWidget);
      expect(find.text('ketuk 1'), findsOneWidget);
    });
  });
}
