import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/features/isyaratku/providers/isyaratku_provider.dart';
import 'package:inkusense/models/child_profile.dart';
import 'package:inkusense/models/riwayat_model.dart';
import 'package:inkusense/services/active_child_store.dart';
import 'package:inkusense/services/backend_status.dart';
import 'package:inkusense/services/riwayat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);
const _ani = ChildProfile(id: 'c1', displayName: 'Ani');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = RiwayatService();

  group('waktu (koreksi 1)', () {
    test('dikirim dalam UTC dengan penanda Z', () {
      // 10.00 WIB = 03.00 UTC.
      final wib = DateTime.parse('2026-12-19T10:00:00+07:00');

      expect(RiwayatService.toDbTime(wib), '2026-12-19T03:00:00.000Z');
    });

    test('waktu lokal perangkat dikonversi ke UTC, bukan ditulis apa adanya',
        () {
      final local = DateTime(2026, 12, 19, 10, 30);
      final sent = RiwayatService.toDbTime(local);

      expect(sent, endsWith('Z'));
      expect(DateTime.parse(sent).isAtSameMomentAs(local), isTrue);
      expect(sent, local.toUtc().toIso8601String());
    });

    test('ditampilkan dalam waktu lokal perangkat', () {
      final shown = RiwayatService.fromDbTime('2026-12-19T03:00:00+00:00');

      expect(shown.isUtc, isFalse);
      expect(shown.isAtSameMomentAs(DateTime.utc(2026, 12, 19, 3)), isTrue);
      expect(shown, DateTime.utc(2026, 12, 19, 3).toLocal());
    });
  });

  group('skor IngatKu (koreksi 6)', () {
    test('dibulatkan ke bilangan bulat 0–100', () {
      expect(RiwayatService.quizScore(2, 3), 67);
      expect(RiwayatService.quizScore(1, 3), 33);
      expect(RiwayatService.quizScore(1, 8), 13); // 12,5 → 13
      expect(RiwayatService.quizScore(0, 5), 0);
      expect(RiwayatService.quizScore(5, 5), 100);
      expect(RiwayatService.quizScore(7, 5), 100); // dijepit
    });
  });

  test('mode isyarat dipetakan ke nilai kolom sign_mode', () {
    expect(IsyaratKuProvider.signModeFor(isSibi: true), 'SIBI');
    expect(IsyaratKuProvider.signModeFor(isSibi: false), 'BISINDO');
  });

  test('jenis riwayat dipetakan ke kind di database', () {
    expect(RiwayatKind.simbolKu.dbValue, 'symbol_sentence');
    expect(RiwayatKind.ekspresiKu.dbValue, 'tts_text');
    expect(RiwayatKind.captionKu.dbValue, 'speech_caption');
    expect(RiwayatKind.isyaratKu.dbValue, 'sign');
  });

  group('dengan server palsu', () {
    late FakeBackend server;
    const store = ActiveChildStore();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      server = FakeBackend();
      await startSupabase(server);
      await signInRegistered();
      await store.set('u1', _ani);
    });

    tearDown(stopSupabase);

    Iterable<RecordedRequest> posts() => server.requests.where(
          (r) => r.method == 'POST' && r.path.startsWith('/rest/v1/'),
        );

    group('menyimpan', () {
      test('payload: id UUID dari klien, UTC, tanpa created_at/recorded_by',
          () async {
        final at = DateTime(2026, 12, 19, 10, 30);
        final result = await service.saveEvent(
          kind: RiwayatKind.ekspresiKu,
          text: '  Aku mau minum  ',
          occurredAt: at,
        );

        expect(result.status, SaveStatus.saved);
        expect(result.message, contains('Ani'));
        final request = server.to('POST', 'communication_events').single;
        final row = request.jsonBody;
        expect(row.keys.toSet(), {
          'id',
          'child_id',
          'kind',
          'text_content',
          'occurred_at',
        });
        expect(row['id'], matches(_uuidV4));
        expect(row['child_id'], 'c1');
        expect(row['kind'], 'tts_text');
        expect(row['text_content'], 'Aku mau minum');
        expect(row['occurred_at'], at.toUtc().toIso8601String());
        expect(row['occurred_at'] as String, endsWith('Z'));
        // Kirim ulang aman: baris yang sudah ada diabaikan.
        expect(request.query['on_conflict'], 'id');
        expect(request.prefer, contains('resolution=ignore-duplicates'));
      });

      test('IsyaratKu menyimpan sign_mode', () async {
        final result = await service.saveEvent(
          kind: RiwayatKind.isyaratKu,
          text: 'HALO',
          signMode: 'BISINDO',
        );

        expect(result.isSaved, isTrue);
        final row = server.to('POST', 'communication_events').single.jsonBody;
        expect(row['kind'], 'sign');
        expect(row['sign_mode'], 'BISINDO');
      });

      test('sign_mode hanya untuk IsyaratKu dan hanya SIBI/BISINDO', () async {
        expect(
          (await service.saveEvent(
            kind: RiwayatKind.ekspresiKu,
            text: 'halo',
            signMode: 'SIBI',
          ))
              .status,
          SaveStatus.invalid,
        );
        expect(
          (await service.saveEvent(
            kind: RiwayatKind.isyaratKu,
            text: 'halo',
            signMode: 'ASL',
          ))
              .status,
          SaveStatus.invalid,
        );
        expect(posts(), isEmpty);
      });

      test('koneksi putus sekali: dikirim ulang dengan id yang sama', () async {
        server.saveNetworkFailures = 1;

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.saved);
        final sent = server.to('POST', 'communication_events').toList();
        expect(sent, hasLength(2));
        expect(sent[0].jsonBody['id'], sent[1].jsonBody['id']);
        expect(server.events, hasLength(1));
      });

      test('koneksi tetap putus: pesan koneksi, bukan sukses', () async {
        server.saveNetworkFailures = 5;

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.connection);
        expect(result.isSaved, isFalse);
        expect(result.message, contains('koneksi'));
        expect(server.to('POST', 'communication_events'), hasLength(2));
      });

      test('ditolak RLS: alasan jelas', () async {
        server.saveErrorCode = '42501';

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.rejected);
        expect(result.message, contains('Pilih ulang profil anak'));
      });

      test('tamu tidak mengirim apa pun', () async {
        await signInGuest();

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.guest);
        expect(result.message, contains('tamu'));
        expect(posts(), isEmpty);
      });

      test('tanpa anak aktif tidak mengirim apa pun', () async {
        await store.clear('u1');

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.noActiveChild);
        expect(result.message, contains('profil anak'));
        expect(posts(), isEmpty);
      });

      test('backend tidak tersedia tidak mengirim apa pun', () async {
        BackendStatus.isSupabaseAvailable = false;
        addTearDown(() => BackendStatus.isSupabaseAvailable = true);

        final result =
            await service.saveEvent(kind: RiwayatKind.simbolKu, text: 'makan');

        expect(result.status, SaveStatus.backendUnavailable);
        expect(result.isSaved, isFalse);
        expect(posts(), isEmpty);
      });

      test('teks kosong tidak dikirim', () async {
        final result =
            await service.saveEvent(kind: RiwayatKind.captionKu, text: '   ');

        expect(result.status, SaveStatus.empty);
        expect(posts(), isEmpty);
      });

      test('lebih dari 5000 karakter: ditolak dengan pesan, tidak dipotong',
          () async {
        final result = await service.saveEvent(
          kind: RiwayatKind.captionKu,
          text: 'a' * 5001,
        );

        expect(result.status, SaveStatus.tooLong);
        expect(result.message, contains('5001'));
        expect(result.message, contains('tidak dipotong'));
        expect(posts(), isEmpty);
      });

      test('tepat 5000 karakter tersimpan utuh', () async {
        final text = 'é' * 5000;

        final result =
            await service.saveEvent(kind: RiwayatKind.captionKu, text: text);

        expect(result.status, SaveStatus.saved);
        final row = server.to('POST', 'communication_events').single.jsonBody;
        expect(row['text_content'], text);
      });

      test('kuis: skor dan jumlah soal berupa angka', () async {
        final result = await service.saveQuizAttempt(
          correctAnswers: 2,
          totalQuestions: 3,
          occurredAt: DateTime.utc(2026, 12, 19, 3),
        );

        expect(result.status, SaveStatus.saved);
        final row = server.to('POST', 'quiz_attempts').single.jsonBody;
        expect(row.keys.toSet(), {
          'id',
          'child_id',
          'score',
          'total_questions',
          'occurred_at',
        });
        expect(row['score'], 67);
        expect(row['total_questions'], 3);
        expect(row['occurred_at'], '2026-12-19T03:00:00.000Z');
      });

      test('kuis tidak valid tidak dikirim', () async {
        expect(
          (await service.saveQuizAttempt(correctAnswers: 0, totalQuestions: 0))
              .status,
          SaveStatus.invalid,
        );
        expect(
          (await service.saveQuizAttempt(correctAnswers: 4, totalQuestions: 3))
              .status,
          SaveStatus.invalid,
        );
        expect(posts(), isEmpty);
      });

      test('id yang sama dua kali hanya menjadi satu baris', () async {
        await service.saveQuizAttempt(
          correctAnswers: 1,
          totalQuestions: 2,
          id: 'sama',
        );
        await service.saveQuizAttempt(
          correctAnswers: 1,
          totalQuestions: 2,
          id: 'sama',
        );

        expect(server.quizzes, hasLength(1));
      });
    });

    group('memuat (koreksi 3)', () {
      test('urut occurred_at terbaru, limit 200 per tabel, anak aktif saja',
          () async {
        await service.loadRiwayat();

        for (final table in ['communication_events', 'quiz_attempts']) {
          final request = server.to('GET', table).single;
          expect(request.query['order'], startsWith('occurred_at.desc'));
          expect(request.query['limit'], '200');
          expect(request.query['child_id'], 'eq.c1');
        }
      });

      test('kedua tabel digabung, terbaru di atas, waktu lokal', () async {
        server.events.addAll([
          eventRow('e1', 'c1', '2026-12-19T01:00:00+00:00', kind: 'symbol_sentence'),
          eventRow('e2', 'c1', '2026-12-19T03:00:00+00:00',
              kind: 'sign', signMode: 'SIBI'),
          eventRow('lain', 'c9', '2026-12-19T05:00:00+00:00'),
        ]);
        server.quizzes.add(quizRow('q1', 'c1', '2026-12-19T02:00:00+00:00',
            score: 67, total: 3));

        final result = await service.loadRiwayat();

        expect(result.status, RiwayatLoadStatus.ok);
        expect(result.truncated, isFalse);
        expect(result.items.map((i) => i.id), ['e2', 'q1', 'e1']);
        expect(result.items.map((i) => i.fitur),
            ['IsyaratKu', 'IngatKu', 'SimbolKu']);
        expect(result.items[0].detail, {'mode_isyarat': 'SIBI'});
        expect(result.items[1].source, RiwayatSource.quizAttempts);
        expect(result.items[1].deskripsi, 'Skor 67 dari 100 (3 soal)');
        expect(result.items[0].occurredAt.isUtc, isFalse);
      });

      test('batas tercapai: ditandai, data lama tidak dihapus', () async {
        for (var i = 0; i < 205; i++) {
          final at = DateTime.utc(2026, 12, 1).add(Duration(hours: i));
          server.events.add(eventRow('e$i', 'c1', at.toIso8601String()));
        }
        // Lebih tua dari 200 event terbaru: disembunyikan agar tidak ada celah.
        server.quizzes.add(quizRow('lama', 'c1', '2026-11-01T00:00:00Z'));
        server.quizzes.add(quizRow('baru', 'c1', '2026-12-31T00:00:00Z'));

        final result = await service.loadRiwayat();

        expect(result.truncated, isTrue);
        expect(result.items.map((i) => i.id), contains('baru'));
        expect(result.items.map((i) => i.id), isNot(contains('lama')));
        expect(result.items.where((i) => i.source == RiwayatSource.communicationEvents),
            hasLength(200));
        expect(server.requests.where((r) => r.method == 'DELETE'), isEmpty);
        expect(server.events, hasLength(205));
      });

      test('belum ada data berbeda dengan gagal memuat', () async {
        final empty = await service.loadRiwayat();
        expect(empty.status, RiwayatLoadStatus.ok);
        expect(empty.items, isEmpty);

        server.riwayatOffline = true;
        final failed = await service.loadRiwayat();
        expect(failed.status, RiwayatLoadStatus.failed);
        expect(failed.message, isNotEmpty);
      });

      test('tamu dan tanpa anak aktif punya status sendiri', () async {
        await store.clear('u1');
        expect((await service.loadRiwayat()).status,
            RiwayatLoadStatus.noActiveChild);

        await signInGuest();
        expect((await service.loadRiwayat()).status, RiwayatLoadStatus.guest);
        expect(server.to('GET', 'communication_events'), isEmpty);
      });
    });

    group('menghapus', () {
      RiwayatModel item(String id) => RiwayatModel(
            id: id,
            childId: 'c1',
            source: RiwayatSource.quizAttempts,
            fitur: 'IngatKu',
            judul: 'Menyelesaikan kuis',
            occurredAt: DateTime.utc(2026, 12, 19),
          );

      test('berhasil bila server benar-benar menghapus satu baris', () async {
        server.quizzes.add(quizRow('q1', 'c1', '2026-12-19T00:00:00Z'));

        await service.deleteRiwayat(item('q1'));

        final request = server.to('DELETE', 'quiz_attempts').single;
        expect(request.query['id'], 'eq.q1');
        expect(server.quizzes, isEmpty);
      });

      test('0 baris terhapus (RLS) dilaporkan sebagai gagal', () async {
        server.quizzes.add(quizRow('q1', 'c1', '2026-12-19T00:00:00Z'));
        server.deleteAllowed = false;

        await expectLater(
          service.deleteRiwayat(item('q1')),
          throwsA(isA<RiwayatException>()
              .having((e) => e.message, 'message', contains('tidak terhapus'))),
        );
      });
    });
  });
}
