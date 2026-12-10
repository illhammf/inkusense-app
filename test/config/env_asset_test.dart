import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

const _variables = [
  'SUPABASE_URL',
  'SUPABASE_ANON_KEY',
  'GOOGLE_WEB_CLIENT_ID',
  'GOOGLE_IOS_CLIENT_ID',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Hanya boolean yang di-assert, supaya nilai .env tidak pernah tercetak.
  test('.env ikut dibundel sebagai asset Flutter', () async {
    await dotenv.load(fileName: '.env');

    for (final name in _variables) {
      expect(dotenv.env.containsKey(name), isTrue, reason: '$name tidak ada');
    }
  });

  test('.env.example memuat semua nama variabel tanpa nilai', () {
    final entries = File('.env.example')
        .readAsLinesSync()
        .where((line) => line.trim().isNotEmpty && !line.startsWith('#'))
        .toList();

    expect(entries, [for (final name in _variables) '$name=']);
  });
}
