import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/main.dart';
import 'package:inkusense/screens/auth/login_screen.dart';
import 'package:inkusense/screens/home_screen.dart';
import 'package:inkusense/services/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';

String _fieldText(WidgetTester tester, int index) => tester
    .widget<EditableText>(find.byType(EditableText).at(index))
    .controller
    .text;

Future<void> _fillLogin(
  WidgetTester tester, {
  String email = testEmail,
  String password = testPassword,
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
}

/// Seluruh isi SharedPreferences, untuk mencari password yang tersimpan.
Future<String> _dumpPreferences() async {
  final prefs = await SharedPreferences.getInstance();
  return [for (final key in prefs.getKeys()) '$key=${prefs.get(key)}']
      .join('\n');
}

void main() {
  late FakeAuthServer server;

  setUp(() async {
    server = FakeAuthServer();
    SharedPreferences.setMockInitialValues({});
    await startSupabase(server);
  });

  tearDown(stopSupabase);

  void authTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      usePhoneScreen(tester);
      mockGoogleSignIn(tester);
      await ignoringLayoutNoise(() async {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  /// Mengisi preferensi tanpa mengganti instance yang sudah dipakai SDK.
  Future<void> seed(Map<String, String> values) async {
    final prefs = await SharedPreferences.getInstance();
    for (final entry in values.entries) {
      await prefs.setString(entry.key, entry.value);
    }
  }

  Future<void> openLogin(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
  }

  authTest('start aplikasi menghapus password lama saja', (tester) async {
    await seed({
      'saved_email': testEmail,
      'saved_password': testPassword,
      'jadwalku_schedules': '[]',
    });

    await tester.pumpWidget(const InkuSenseApp());
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('saved_password'), isFalse);
    expect(prefs.getString('saved_email'), testEmail);
    expect(prefs.getString('jadwalku_schedules'), '[]');
  });

  authTest('form login mengisi email saja, bukan password', (tester) async {
    await seed({'saved_email': testEmail, 'saved_password': testPassword});

    await openLogin(tester);

    expect(_fieldText(tester, 0), testEmail);
    expect(_fieldText(tester, 1), isEmpty);
  });

  authTest('login berhasil: password tidak tersimpan di mana pun', (
    tester,
  ) async {
    await openLogin(tester);
    await _fillLogin(tester);
    await tapAndSettle(tester, find.text('MASUK'));

    expect(find.byType(HomeScreen), findsOneWidget);
    final stored = await _dumpPreferences();
    expect(stored, isNot(contains(testPassword)));
    expect(stored, contains('saved_email=$testEmail'));
  });

  authTest('login ditolak: pesan ramah, tetap di layar login', (tester) async {
    server.rejectLogin = true;

    await openLogin(tester);
    await _fillLogin(tester);
    await tapAndSettle(tester, find.text('MASUK'));

    expect(find.text('Email atau password salah.'), findsOneWidget);
    expect(find.textContaining('Invalid login'), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);
  });

  authTest('format email salah tidak dikirim ke server', (tester) async {
    await openLogin(tester);
    await _fillLogin(tester, email: 'bukan-email');
    await tapAndSettle(tester, find.text('MASUK'));

    expect(find.textContaining('Format email tidak valid'), findsOneWidget);
    expect(server.loginRequests, 0);
  });

  authTest('ketuk dua kali hanya mengirim satu login', (tester) async {
    server.holdLogin = Completer<void>();
    await openLogin(tester);
    await _fillLogin(tester);
    await tester.ensureVisible(find.text('MASUK'));

    await tester.tap(find.text('MASUK'));
    await tester.tap(find.text('MASUK'));
    await tester.pump();

    expect(server.loginRequests, 1);

    server.holdLogin!.complete();
    await tester.pumpAndSettle();
  });

  Future<void> loginThroughApp(WidgetTester tester) async {
    await tester.pumpWidget(const InkuSenseApp());
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('MULAI SEKARANG'));
    for (var page = 0; page < 3; page++) {
      await tapAndSettle(tester, find.byIcon(Icons.arrow_forward).last);
    }
    await _fillLogin(tester);
    await tapAndSettle(tester, find.text('MASUK'));
  }

  Future<void> logoutFromProfile(WidgetTester tester) async {
    await tapAndSettle(tester, find.text('Profil').last);
    await tapAndSettle(tester, find.text('Keluar Akun').last);
    await tapAndSettle(tester, find.text('Keluar'));
  }

  for (final offline in [false, true]) {
    final condition = offline ? 'saat jaringan putus' : 'normal';

    authTest('logout $condition: sesi berakhir dan form kosong', (tester) async {
      server.logoutOffline = offline;
      await loginThroughApp(tester);

      await logoutFromProfile(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.textContaining('Gagal logout'), findsNothing);
      expect(SupabaseService().currentUser, isNull);
      expect(_fieldText(tester, 1), isEmpty);
      final stored = await _dumpPreferences();
      expect(stored, isNot(contains('refresh-palsu')));
      expect(stored, isNot(contains(testPassword)));
    });
  }

  authTest('logout tetap mengakhiri sesi walau Google sign-out gagal', (
    tester,
  ) async {
    mockGoogleSignIn(tester, signOutFails: true);
    await loginThroughApp(tester);

    await logoutFromProfile(tester);

    expect(SupabaseService().currentUser, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  for (final fails in [false, true]) {
    final result = fails ? 'gagal' : 'berhasil';

    authTest('hapus akun $result: sesi berakhir dan kembali ke login', (
      tester,
    ) async {
      server.deleteAccountFails = fails;
      await loginThroughApp(tester);
      await tapAndSettle(tester, find.text('Profil').last);
      await tapAndSettle(tester, find.text('Pengaturan Keamanan'));
      await tapAndSettle(tester, find.text('Hapus Akun').first);
      await tapAndSettle(tester, find.byType(TextButton).last);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(SupabaseService().currentUser, isNull);
      expect(
        find.textContaining('memerlukan konfigurasi server'),
        fails ? findsOneWidget : findsNothing,
      );
    });
  }

  authTest('hapus akun saat offline: tetap pesan ramah, bukan detail SDK', (
    tester,
  ) async {
    server.deleteAccountFails = true;
    server.logoutOffline = true;
    await loginThroughApp(tester);
    await tapAndSettle(tester, find.text('Profil').last);
    await tapAndSettle(tester, find.text('Pengaturan Keamanan'));
    await tapAndSettle(tester, find.text('Hapus Akun').first);
    await tapAndSettle(tester, find.byType(TextButton).last);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.textContaining('memerlukan konfigurasi server'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });

  authTest('sesi dipulihkan setelah aplikasi dibuka ulang', (tester) async {
    await loginThroughApp(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await stopSupabase();
      await startSupabase(server);
    });
    await tester.pumpWidget(const InkuSenseApp());
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('MULAI SEKARANG'));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(server.loginRequests, 1);

    // Logout dari sesi hasil pemulihan juga harus kembali ke login.
    await logoutFromProfile(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
