import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/models/child_profile.dart';
import 'package:inkusense/services/active_child_store.dart';
import 'package:inkusense/services/backend_status.dart';
import 'package:inkusense/services/child_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

const _ani = ChildProfile(id: 'c1', displayName: 'Ani');
const _budi = ChildProfile(id: 'c2', displayName: 'Budi');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend server;
  const store = ActiveChildStore();
  final gate = ChildGate();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeBackend();
    await startSupabase(server);
  });

  tearDown(stopSupabase);

  int listRequests() => server.to('GET', 'child_profiles').length;

  group('tidak pernah mengunci pengguna', () {
    test('backend tidak tersedia: langsung Home', () async {
      await signInRegistered();
      BackendStatus.isSupabaseAvailable = false;
      addTearDown(() => BackendStatus.isSupabaseAvailable = true);

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>());
      expect(listRequests(), 0);
    });

    test('tamu: langsung Home tanpa memuat daftar anak', () async {
      await signInGuest();

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>().having((o) => o.active, 'active', null));
      expect(listRequests(), 0);
    });

    test('offline tanpa anak tersimpan: Home dengan pesan', () async {
      await signInRegistered();
      server.childrenOffline = true;

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(
        outcome,
        isA<GoHome>()
            .having((o) => o.notice, 'notice', ChildGate.loadFailedNotice),
      );
    });

    test('offline dengan anak tersimpan: anak tersimpan tetap dipakai',
        () async {
      await signInRegistered();
      await store.set('u1', _ani);
      server.childrenOffline = true;

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>().having((o) => o.active, 'active', _ani));
      expect(await store.get('u1'), _ani);
    });
  });

  group('setelah login', () {
    setUp(signInRegistered);

    test('belum punya anak: layar buat profil', () async {
      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<ShowCreate>());
    });

    test('belum punya anak dan pernah "Nanti saja": langsung Home', () async {
      await store.setSetupSkipped('u1');

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>());
    });

    test('satu anak: dipilih otomatis', () async {
      server.addChild('c1', 'Ani');

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>().having((o) => o.active, 'active', _ani));
      expect(await store.get('u1'), _ani);
    });

    test('lebih dari satu anak: pilihan, dengan anak aktif ditandai',
        () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await store.set('u1', _budi);

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(
        outcome,
        isA<ShowPicker>()
            .having((o) => o.children, 'children', [_ani, _budi])
            .having((o) => o.current, 'current', _budi),
      );
    });

    test('anak aktif tidak ada lagi: pilihan dihapus, kembali memilih',
        () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await store.set('u1', const ChildProfile(id: 'hilang', displayName: 'X'));

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<ShowPicker>().having((o) => o.current, 'current', null));
      expect(await store.get('u1'), isNull);
    });

    test('nama anak aktif berubah di server: nama tersimpan diperbarui',
        () async {
      server.addChild('c1', 'Ani Baru');
      await store.set('u1', _ani);

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<GoHome>());
      expect((await store.get('u1'))!.displayName, 'Ani Baru');
    });

    test('lebih dari satu anak dan pernah "Nanti saja": pilihan tetap muncul',
        () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await store.setSetupSkipped('u1');

      final outcome = await gate.decide(ChildGateMode.afterLogin);

      expect(outcome, isA<ShowPicker>());
    });
  });

  group('aplikasi dibuka ulang', () {
    setUp(signInRegistered);

    test('anak tersimpan: langsung Home, diperiksa di latar belakang',
        () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await store.set('u1', _ani);

      final outcome = await gate.decide(ChildGateMode.appStart);

      expect(outcome, isA<GoHome>().having((o) => o.active, 'active', _ani));
      final check = (outcome as GoHome).backgroundCheck;
      expect(check, isNotNull);
      expect(await check, isNull); // masih sah
      expect(await store.get('u1'), _ani);
    });

    test('pemeriksaan latar belakang: anak hilang → pilihan dihapus', () async {
      server.addChild('c2', 'Budi');
      await store.set('u1', _ani);

      final outcome = await gate.decide(ChildGateMode.appStart) as GoHome;

      expect(await outcome.backgroundCheck, [_budi]);
      expect(await store.get('u1'), isNull);
    });

    test('pemeriksaan latar belakang gagal: anak tersimpan tetap dipakai',
        () async {
      await store.set('u1', _ani);
      server.childrenOffline = true;

      final outcome = await gate.decide(ChildGateMode.appStart) as GoHome;

      expect(await outcome.backgroundCheck, isNull);
      expect(await store.get('u1'), _ani);
    });

    test('banyak anak dan pernah "Nanti saja": tidak ditanya lagi', () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await store.setSetupSkipped('u1');

      final outcome = await gate.decide(ChildGateMode.appStart);

      expect(outcome, isA<GoHome>().having((o) => o.active, 'active', null));
    });

    test('banyak anak, belum memilih, belum "Nanti saja": pilihan', () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');

      final outcome = await gate.decide(ChildGateMode.appStart);

      expect(outcome, isA<ShowPicker>());
    });
  });
}
