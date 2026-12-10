import 'package:flutter_test/flutter_test.dart';
import 'package:inkusense/services/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menguji inisialisasi SDK asli dengan konfigurasi palsu.
/// Tidak membuktikan koneksi ke server Supabase.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SDK asli terinisialisasi dan client dapat dipakai', () async {
    SharedPreferences.setMockInitialValues({});

    final ready = await SupabaseService.initialize(
      url: 'https://contoh.supabase.invalid',
      anonKey: 'sb_publishable_palsu',
    );

    expect(ready, isTrue);
    expect(SupabaseService().clientOrNull, isNotNull);
    expect(SupabaseService().currentUser, isNull);
  });
}
