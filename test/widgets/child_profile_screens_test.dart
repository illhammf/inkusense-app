import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/models/child_profile.dart';
import 'package:inkusense/screens/child_gate_screen.dart';
import 'package:inkusense/screens/home_screen.dart';
import 'package:inkusense/screens/pilih_anak_screen.dart';
import 'package:inkusense/screens/profile_screen.dart';
import 'package:inkusense/screens/welcome_profile_screen.dart';
import 'package:inkusense/services/active_child_store.dart';
import 'package:inkusense/services/child_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';
import '../support/fake_backend.dart';

const _ani = ChildProfile(id: 'c1', displayName: 'Ani');
const _budi = ChildProfile(id: 'c2', displayName: 'Budi');
const _store = ActiveChildStore();

final _nameField = find.byKey(const Key('child_name_field'));
final _saveButton = find.byKey(const Key('child_save_button'));
final _skipButton = find.byKey(const Key('child_skip_button'));
final _message = find.byKey(const Key('child_form_message'));

/// Memberi giliran ke event loop asli (HTTP palsu) tanpa menunggu animasi
/// selesai: spinner berputar terus sehingga pumpAndSettle tidak bisa dipakai.
Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

bool _enabled(WidgetTester tester) =>
    tester.widget<ElevatedButton>(_saveButton).onPressed != null;

void main() {
  late FakeBackend server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeBackend();
    await startSupabase(server);
    await signInRegistered();
  });

  tearDown(stopSupabase);

  void screenTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      usePhoneScreen(tester);
      mockGoogleSignIn(tester);
      await ignoringLayoutNoise(() async {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  /// Membuka [screen] di atas halaman awal dan mencatat hasil `pop`-nya.
  Future<List<Object?>> open(WidgetTester tester, Widget screen) async {
    final popped = <Object?>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              final result = await Navigator.of(context).push<Object?>(
                MaterialPageRoute<Object?>(builder: (_) => screen),
              );
              popped.add(result);
            },
            child: const Text('buka'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    return popped;
  }

  group('layar buat profil anak (koreksi 2)', () {
    screenTest('tombol simpan nonaktif selama proses, RPC terkirim sekali', (
      tester,
    ) async {
      server.holdCreate = Completer<void>();
      final popped =
          await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tester.enterText(_nameField, 'Ani');
      await tester.tap(_saveButton);
      await _flush(tester);

      expect(_enabled(tester), isFalse);
      await tester.tap(_saveButton, warnIfMissed: false);
      await _flush(tester);
      expect(server.createRequests, 1);

      server.holdCreate!.complete();
      await settle(tester);

      expect(popped.single, const ChildProfile(id: 'c-baru-1', displayName: 'Ani'));
      expect((await _store.get('u1'))?.id, 'c-baru-1');
    });

    screenTest('koneksi putus setelah tersimpan: daftar dimuat ulang, tidak '
        'membuat dobel', (tester) async {
      server.createMode = CreateChildMode.lostAfterSaving;
      final popped =
          await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(server.createRequests, 1);
      expect(server.to('GET', 'child_profiles'), hasLength(1));
      expect(server.children, hasLength(1));
      expect((popped.single as ChildProfile?)?.id, 'c-baru-1');
      expect((await _store.get('u1'))?.id, 'c-baru-1');
    });

    screenTest('koneksi putus sebelum tersimpan: boleh simpan lagi setelah '
        'daftar dicek', (tester) async {
      server.createMode = CreateChildMode.lostBeforeSaving;
      final popped =
          await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(server.createRequests, 1);
      expect(server.to('GET', 'child_profiles'), hasLength(1));
      expect(tester.widget<Text>(_message).data, contains('belum tersimpan'));
      expect(_enabled(tester), isTrue);
      expect(popped, isEmpty);

      server.createMode = CreateChildMode.ok;
      await tapAndSettle(tester, _saveButton);

      expect(server.createRequests, 2);
      expect((popped.single as ChildProfile?)?.displayName, 'Ani');
    });

    screenTest('daftar juga gagal dimuat: PERIKSA ULANG, RPC tidak dikirim '
        'lagi', (tester) async {
      server
        ..createMode = CreateChildMode.lostAfterSaving
        ..childrenOffline = true;
      final popped =
          await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(find.text('PERIKSA ULANG'), findsOneWidget);
      await tapAndSettle(tester, _saveButton); // masih offline
      expect(find.text('PERIKSA ULANG'), findsOneWidget);

      server.childrenOffline = false;
      await tapAndSettle(tester, _saveButton);

      expect(server.createRequests, 1);
      expect((popped.single as ChildProfile?)?.id, 'c-baru-1');
    });

    screenTest('daftar anak belum diketahui dan gagal dimuat: RPC tidak '
        'dikirim', (tester) async {
      server.childrenOffline = true;
      await open(tester, const WelcomeProfileScreen());

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(server.createRequests, 0);
      expect(tester.widget<Text>(_message).data, contains('koneksi'));
      expect(_enabled(tester), isTrue);
    });

    screenTest('batas 10 anak: pesan server tampil', (tester) async {
      server.createMode = CreateChildMode.limit;
      await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(tester.widget<Text>(_message).data, contains('Batas 10'));
    });

    screenTest('nama kosong tidak dikirim', (tester) async {
      await open(tester, const WelcomeProfileScreen(knownChildren: []));

      await tapAndSettle(tester, _saveButton);

      expect(find.text('Nama panggilan tidak boleh kosong'), findsOneWidget);
      expect(server.createRequests, 0);
    });

    screenTest('"Nanti saja" dari gerbang diingat untuk akun ini (koreksi 5)',
        (tester) async {
      final popped = await open(
        tester,
        const WelcomeProfileScreen(knownChildren: [], fromGate: true),
      );

      await tapAndSettle(tester, _skipButton);

      expect(popped.single, isNull);
      expect(await _store.isSetupSkipped('u1'), isTrue);
      expect(await _store.isSetupSkipped('akun-lain'), isFalse);
    });
  });

  group('tata letak dengan keyboard (koreksi 7)', () {
    for (final size in const [Size(320, 568), Size(360, 640)]) {
      testWidgets(
          'layar ${size.width.toInt()}x${size.height.toInt()}, huruf 2x: '
          'kolom nama dan tombol tidak tertutup keyboard', (tester) async {
        const keyboard = 260.0;
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1
          ..viewInsets = const FakeViewPadding(bottom: keyboard);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        // Tanpa ignoringLayoutNoise: overflow menggagalkan test ini.
        await tester.pumpWidget(
          const MaterialApp(home: WelcomeProfileScreen(knownChildren: [])),
        );
        await tester.pumpAndSettle();

        final visibleBottom = size.height - keyboard;
        for (final target in [_nameField, _saveButton]) {
          final rect = tester.getRect(target);
          expect(rect.top, greaterThanOrEqualTo(0), reason: '$target');
          expect(rect.bottom, lessThanOrEqualTo(visibleBottom),
              reason: '$target');
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('tanpa keyboard di layar kecil tidak overflow', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        const MaterialApp(home: WelcomeProfileScreen(knownChildren: [])),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_saveButton);
      expect(tester.getRect(_saveButton).bottom, lessThanOrEqualTo(568));
    });
  });

  group('gerbang setelah login (A2, A4)', () {
    Future<void> openGate(
      WidgetTester tester, {
      ChildGateMode mode = ChildGateMode.afterLogin,
    }) async {
      await tester.pumpWidget(
        MaterialApp(home: ChildGateScreen(nama: 'Bunda', mode: mode)),
      );
      await settle(tester);
    }

    screenTest('belum ada anak: layar buat profil, "Nanti saja" ke Home', (
      tester,
    ) async {
      await openGate(tester);

      expect(find.byType(WelcomeProfileScreen), findsOneWidget);
      expect(find.text('Nanti saja'), findsOneWidget);
      expect(find.textContaining('usia'), findsNothing);
      expect(find.textContaining('diagnosis'), findsNothing);

      await tapAndSettle(tester, _skipButton);

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    screenTest('belum ada anak: buat profil lalu ke Home dengan anak aktif', (
      tester,
    ) async {
      await openGate(tester);

      await tester.enterText(_nameField, 'Ani');
      await tapAndSettle(tester, _saveButton);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect((await _store.get('u1'))?.displayName, 'Ani');
    });

    screenTest('satu anak: langsung Home', (tester) async {
      server.addChild('c1', 'Ani');

      await openGate(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(await _store.get('u1'), _ani);
    });

    screenTest('lebih dari satu anak: pilih, lalu Home', (tester) async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');

      await openGate(tester);
      expect(find.byType(PilihAnakScreen), findsOneWidget);

      await tapAndSettle(tester, find.text('Budi'));

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(await _store.get('u1'), _budi);
    });

    screenTest('pemilih: "Nanti saja" diingat saat aplikasi dibuka ulang', (
      tester,
    ) async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');

      await openGate(tester);
      await tapAndSettle(tester, find.byKey(const Key('picker_skip_button')));
      expect(find.byType(HomeScreen), findsOneWidget);

      await openGate(tester, mode: ChildGateMode.appStart);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(PilihAnakScreen), findsNothing);
    });

    screenTest('tamu: langsung Home tanpa memuat profil anak', (tester) async {
      await signInGuest();

      await openGate(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(server.to('GET', 'child_profiles'), isEmpty);
    });

    screenTest('gagal memuat: tetap ke Home dengan pesan', (tester) async {
      server.childrenOffline = true;

      await openGate(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text(ChildGate.loadFailedNotice), findsOneWidget);
    });

    screenTest('dibuka ulang, anak aktif sudah dihapus: kembali memilih', (
      tester,
    ) async {
      server
        ..addChild('c2', 'Budi')
        ..addChild('c3', 'Citra');
      await _store.set('u1', _ani);

      await openGate(tester, mode: ChildGateMode.appStart);

      expect(find.byType(PilihAnakScreen), findsOneWidget);
      expect(find.textContaining('tidak ditemukan lagi'), findsOneWidget);
      expect(await _store.get('u1'), isNull);
    });
  });

  group('Profil: ganti dan tambah anak (A3)', () {
    screenTest('anak aktif tampil, bisa diganti', (tester) async {
      server
        ..addChild('c1', 'Ani')
        ..addChild('c2', 'Budi');
      await _store.set('u1', _ani);

      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await settle(tester);
      expect(find.text('Anak aktif: Ani'), findsOneWidget);

      await tapAndSettle(tester, find.byKey(const ValueKey('profile_child_menu')));
      expect(find.byType(PilihAnakScreen), findsOneWidget);
      expect(find.text('Tambah anak'), findsOneWidget);

      await tapAndSettle(tester, find.text('Budi'));

      expect(find.text('Anak aktif: Budi'), findsOneWidget);
      expect(await _store.get('u1'), _budi);
    });

    screenTest('tambah anak dari Profil menjadikannya anak aktif', (
      tester,
    ) async {
      server.addChild('c1', 'Ani');
      await _store.set('u1', _ani);

      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await settle(tester);
      await tapAndSettle(tester, find.byKey(const ValueKey('profile_child_menu')));
      await tapAndSettle(tester, find.byKey(const Key('add_child_button')));
      await tester.enterText(_nameField, 'Budi');
      await tapAndSettle(tester, _saveButton);

      expect(find.text('Anak aktif: Budi'), findsOneWidget);
      expect((await _store.get('u1'))?.displayName, 'Budi');
    });

    screenTest('tamu: menu profil anak memberi penjelasan', (tester) async {
      await signInGuest();

      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await settle(tester);
      expect(find.text('Tidak tersedia dalam mode tamu'), findsOneWidget);

      await tapAndSettle(tester, find.byKey(const ValueKey('profile_child_menu')));

      expect(find.byType(PilihAnakScreen), findsNothing);
      expect(find.textContaining('akun terdaftar'), findsOneWidget);
    });
  });
}
