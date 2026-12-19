import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/services/profile_service.dart';
import 'package:inkusense/services/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend server;
  final service = ProfileService();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeBackend();
    await startSupabase(server);
    await signInRegistered();
  });

  tearDown(stopSupabase);

  Iterable<RecordedRequest> profileWrites() => server.requests.where(
        (r) => r.path.endsWith('/rest/v1/profiles') && r.method != 'GET',
      );

  group('updateProfile', () {
    test('hanya UPDATE full_name dan phone: tanpa email, tanpa insert',
        () async {
      await service.updateProfile(
        fullName: 'Bunda Ani',
        phone: '0812',
        avatarUrl: 'assets/avatar.png',
      );

      final write = profileWrites().single;
      expect(write.method, 'PATCH');
      expect(write.query['id'], 'eq.u1');
      expect(write.jsonBody, {'full_name': 'Bunda Ani', 'phone': '0812'});
    });

    test('baris profil tidak ada: pesan jelas dan tidak membuat baris baru',
        () async {
      server.profileRowMissing = true;

      await expectLater(
        service.updateProfile(fullName: 'Bunda Ani'),
        throwsA(isA<ProfileUpdateException>()
            .having((e) => e.message, 'message', contains('tidak ditemukan'))),
      );
      expect(profileWrites().map((r) => r.method), ['PATCH']);
    });
  });

  group('deleteAccount (menunggu 03C-5)', () {
    test('tidak menghapus apa pun, tidak logout, pesan jujur', () async {
      final before = server.requests.length;

      await expectLater(
        service.deleteAccount(),
        throwsA(isA<AccountDeletionUnavailableException>()
            .having((e) => e.message, 'message', contains('belum tersedia'))),
      );

      expect(server.requests.length, before);
      expect(SupabaseService().currentUser?.id, 'u1');
    });
  });
}
