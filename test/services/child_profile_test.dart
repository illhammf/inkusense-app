import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/models/child_profile.dart';
import 'package:inkusense/services/active_child_store.dart';
import 'package:inkusense/services/child_profile_service.dart';
import 'package:inkusense/utils/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('newUuidV4', () {
    test('format UUID v4 dan tidak berulang', () {
      final ids = List.generate(500, (_) => newUuidV4());
      expect(ids.every(_uuidV4.hasMatch), isTrue);
      expect(ids.toSet().length, ids.length);
    });
  });

  group('ActiveChildStore', () {
    const store = ActiveChildStore();
    const ani = ChildProfile(id: 'c1', displayName: 'Ani');

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('anak aktif disimpan terpisah per akun', () async {
      await store.set('akunA', ani);

      expect(await store.get('akunA'), ani);
      expect(await store.get('akunB'), isNull);
    });

    test('"Nanti saja" diingat per akun dan hilang saat anak dipilih',
        () async {
      await store.setSetupSkipped('akunA');
      expect(await store.isSetupSkipped('akunA'), isTrue);
      expect(await store.isSetupSkipped('akunB'), isFalse);

      await store.set('akunA', ani);
      expect(await store.isSetupSkipped('akunA'), isFalse);
    });

    test('nilai rusak dianggap tidak ada dan dibersihkan', () async {
      SharedPreferences.setMockInitialValues({
        ActiveChildStore.activeKey('akunA'): '{bukan json',
      });

      expect(await store.get('akunA'), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(ActiveChildStore.activeKey('akunA')), isFalse);
    });

    test('clear menghapus anak aktif akun itu saja', () async {
      await store.set('akunA', ani);
      await store.set('akunB', ani);

      await store.clear('akunA');

      expect(await store.get('akunA'), isNull);
      expect(await store.get('akunB'), ani);
    });
  });

  group('ChildProfileService.validateName', () {
    test('kosong atau spasi ditolak', () {
      expect(ChildProfileService.validateName(''), isNotNull);
      expect(ChildProfileService.validateName('   '), isNotNull);
      expect(ChildProfileService.validateName(null), isNotNull);
    });

    test('maksimal 60 karakter, dihitung per karakter seperti database', () {
      expect(ChildProfileService.validateName('a' * 60), isNull);
      expect(ChildProfileService.validateName('a' * 61), contains('60'));
      // Emoji: 60 karakter tetapi 120 unit UTF-16.
      expect(ChildProfileService.validateName('😀' * 60), isNull);
      expect(ChildProfileService.validateName('  Ani  '), isNull);
    });
  });

  group('ChildProfileService dengan server palsu', () {
    late FakeBackend server;
    final service = ChildProfileService();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      server = FakeBackend();
      await startSupabase(server);
      await signInRegistered();
    });

    tearDown(stopSupabase);

    test('daftar anak: kolom terbatas, urut tanggal dibuat', () async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');

      final children = await service.listChildren();

      expect(children.map((c) => c.displayName), ['Ani', 'Budi']);
      final request = server.to('GET', 'child_profiles').single;
      expect(request.query['select'], 'id,display_name');
      expect(request.query['order'], startsWith('created_at.asc'));
    });

    test('daftar anak gagal dimuat: error koneksi yang jelas', () async {
      server.childrenOffline = true;

      await expectLater(
        service.listChildren(),
        throwsA(isA<ChildProfileException>()
            .having((e) => e.kind, 'kind', ChildProfileError.connection)
            .having((e) => e.message, 'message', contains('koneksi'))),
      );
    });

    test('membuat anak memakai RPC dengan nama yang sudah dirapikan', () async {
      final child = await service.createChild('  Ani  ');

      expect(child.displayName, 'Ani');
      final rpc = server.to('POST', 'rpc/create_child_profile').single;
      expect(rpc.jsonBody, {'p_display_name': 'Ani'});
      expect(server.to('POST', 'child_profiles'), isEmpty);
    });

    test('koneksi putus saat membuat: RPC tidak diulang otomatis', () async {
      server.createMode = CreateChildMode.lostBeforeSaving;

      await expectLater(
        service.createChild('Ani'),
        throwsA(isA<ChildProfileException>()
            .having((e) => e.kind, 'kind', ChildProfileError.connection)),
      );
      expect(server.createRequests, 1);
    });

    test('batas 10 anak: pesan dari server diteruskan dengan jelas', () async {
      server.createMode = CreateChildMode.limit;

      await expectLater(
        service.createChild('Ani'),
        throwsA(isA<ChildProfileException>()
            .having((e) => e.kind, 'kind', ChildProfileError.limitReached)
            .having((e) => e.message, 'message', contains('Batas 10'))),
      );
    });

    test('nama tidak valid tidak dikirim ke server', () async {
      await expectLater(
        service.createChild('a' * 61),
        throwsA(isA<ChildProfileException>()
            .having((e) => e.kind, 'kind', ChildProfileError.invalidName)),
      );
      expect(server.createRequests, 0);
    });

    test('tamu tidak dapat memuat atau membuat profil anak', () async {
      await signInGuest();

      await expectLater(
        service.createChild('Ani'),
        throwsA(isA<ChildProfileException>()
            .having((e) => e.kind, 'kind', ChildProfileError.guest)),
      );
      await expectLater(
        service.listChildren(),
        throwsA(isA<ChildProfileException>()),
      );
      expect(server.createRequests, 0);
      expect(server.to('GET', 'child_profiles'), isEmpty);
    });
  });
}
