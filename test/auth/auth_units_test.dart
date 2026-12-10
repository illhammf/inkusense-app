import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/services/auth_error_message.dart';
import 'package:inkusense/services/auth_service.dart';
import 'package:inkusense/services/auth_session_listener.dart';
import 'package:inkusense/utils/auth_validators.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _user = User(
  id: 'u1',
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);

Session _session() =>
    Session(accessToken: 'palsu', tokenType: 'bearer', user: _user);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('validasi input', () {
    test('email', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('tanpa-at'), isNotNull);
      expect(validateEmail('  nama@contoh.com  '), isNull);
    });

    test('password login hanya wajib diisi', () {
      expect(validateLoginPassword('   '), isNotNull);
      expect(validateLoginPassword('a'), isNull);
    });

    test('password baru minimal 6 karakter setelah di-trim', () {
      expect(validateNewPassword('     a'), isNotNull);
      expect(validateNewPassword('abcdef'), isNull);
    });
  });

  group('pesan error', () {
    String message(String code) =>
        authErrorMessage(AuthApiException('detail server', code: code));

    test('kode umum diterjemahkan', () {
      expect(message('invalid_credentials'), 'Email atau password salah.');
      expect(message('email_not_confirmed'), contains('belum diverifikasi'));
      expect(message('weak_password'), contains('terlalu lemah'));
      expect(message('anonymous_provider_disabled'), contains('belum diaktifkan'));
      expect(message('over_request_rate_limit'), contains('Terlalu banyak'));
    });

    test('jaringan putus', () {
      expect(
        authErrorMessage(AuthRetryableFetchException(message: 'SocketException')),
        contains('Periksa koneksi internet'),
      );
    });

    test('backend tidak tersedia', () {
      expect(
        authErrorMessage(StateError('x')),
        contains('Layanan autentikasi belum tersedia'),
      );
    });

    test('detail internal tidak diteruskan ke pengguna', () {
      for (final error in [
        message('kode_baru'),
        authErrorMessage(Exception('https://rahasia.invalid token=abc')),
      ]) {
        expect(error, isNot(contains('detail server')));
        expect(error, isNot(contains('token=')));
      }
    });
  });

  test('Google belum dikonfigurasi: ditolak sebelum memanggil plugin', () async {
    dotenv.clean();

    await expectLater(
      AuthService().signInWithGoogle(),
      throwsA(isA<GoogleSignInNotConfigured>()),
    );
    expect(
      authErrorMessage(const GoogleSignInNotConfigured()),
      contains('belum dikonfigurasi'),
    );
  });

  group('listener sesi', () {
    late StreamController<AuthState> states;
    late int signOuts;

    setUp(() {
      states = StreamController<AuthState>(sync: true);
      signOuts = 0;
      listenForSignOut(states.stream, () => signOuts++);
    });

    tearDown(() => states.close());

    void emit(AuthChangeEvent event, [Session? session]) =>
        states.add(AuthState(event, session));

    test('sesi yang berakhir memicu kembali ke login', () {
      emit(AuthChangeEvent.initialSession, _session());
      emit(AuthChangeEvent.signedOut);

      expect(signOuts, 1);
    });

    test('tanpa sesi sebelumnya tidak memicu apa pun', () {
      emit(AuthChangeEvent.initialSession);
      emit(AuthChangeEvent.signedOut);

      expect(signOuts, 0);
    });

    test('error refresh karena jaringan tidak mengeluarkan pengguna', () {
      emit(AuthChangeEvent.signedIn, _session());
      states.addError(AuthRetryableFetchException());

      expect(signOuts, 0);
    });
  });
}
