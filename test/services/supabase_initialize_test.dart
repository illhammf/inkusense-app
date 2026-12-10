import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/services/backend_status.dart';
import 'package:inkusense/services/supabase_service.dart';

/// JWT palsu hanya untuk menguji pembacaan klaim `role`.
String _fakeJwt(String role) {
  String part(Map<String, String> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part({'role': role})}.palsu';
}

const _url = 'https://contoh.supabase.invalid';

void main() {
  late int calls;

  Future<void> fakeInit(String url, String anonKey) async => calls++;

  Future<bool> init({String url = _url, String? key}) =>
      SupabaseService.initialize(
        url: url,
        anonKey: key ?? _fakeJwt('anon'),
        initializer: fakeInit,
      );

  setUp(() {
    calls = 0;
    SupabaseService.resetForTesting();
  });

  test('konfigurasi valid: diinisialisasi dan status aktif', () async {
    expect(await init(), isTrue);
    expect(calls, 1);
    expect(BackendStatus.isSupabaseAvailable, isTrue);
  });

  test('tidak menginisialisasi dua kali', () async {
    await init();

    expect(await init(), isTrue);
    expect(calls, 1);
  });

  test('menerima publishable key dan http untuk server lokal', () async {
    expect(
      await init(url: 'http://10.0.2.2:54321', key: 'sb_publishable_palsu'),
      isTrue,
    );
  });

  final rejected = <String, ({String url, String key})>{
    'URL kosong': (url: '', key: 'sb_publishable_palsu'),
    'key kosong': (url: _url, key: '   '),
    'URL tanpa skema': (url: 'contoh.supabase.invalid', key: 'k'),
    'URL tanpa host': (url: 'https://', key: 'k'),
    'http ke server publik': (url: 'http://contoh.invalid', key: 'k'),
    'secret key': (url: _url, key: 'sb_secret_palsu'),
    'service_role JWT': (url: _url, key: _fakeJwt('service_role')),
  };

  for (final MapEntry(key: name, value: config) in rejected.entries) {
    test('ditolak: $name', () async {
      expect(await init(url: config.url, key: config.key), isFalse);
      expect(calls, 0);
      expect(BackendStatus.isSupabaseAvailable, isFalse);
    });
  }

  test('kegagalan inisialisasi tidak melempar error', () async {
    final result = await SupabaseService.initialize(
      url: _url,
      anonKey: _fakeJwt('anon'),
      initializer: (url, anonKey) async => throw Exception('gagal'),
    );

    expect(result, isFalse);
    expect(BackendStatus.isSupabaseAvailable, isFalse);
  });
}
