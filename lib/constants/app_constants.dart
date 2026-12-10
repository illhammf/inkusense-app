import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  // Aman dipanggil walau dotenv belum/gagal dimuat.
  static String _read(String name) =>
      dotenv.isInitialized ? dotenv.env[name] ?? '' : '';

  // Supabase
  static String get supabaseUrl => _read('SUPABASE_URL');
  
  static String get supabaseAnonKey => _read('SUPABASE_ANON_KEY');
  
  // Web Client ID untuk Google Sign-In (Dari Google Cloud Console)
  static String get googleWebClientId => _read('GOOGLE_WEB_CLIENT_ID');
  
  // iOS Client ID (Jika build untuk iOS)
  static String get googleIosClientId => _read('GOOGLE_IOS_CLIENT_ID');
}
