import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/simbol_model.dart';

class SimbolkuService {
  SupabaseClient get _client => SupabaseService().client;
  static const String _cacheKey = 'simbolku_cache_data';

  /// Mengambil data simbol dari Supabase.
  /// Jika offline atau gagal, akan otomatis membaca dari cache (SharedPreferences).
  Future<List<SimbolModel>> getSimbols() async {
    try {
      // Ambil data dari tabel simbolku_data
      final response = await _client
          .from('simbolku_data')
          .select()
          .order('created_at', ascending: true);

      final List<dynamic> data = response;
      
      // Simpan salinan ke local storage (cache) untuk mode offline
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(data));

      return data.map((json) => SimbolModel.fromJson(json)).toList();
    } catch (e) {
      // Jika terjadi error (misal offline), baca dari cache
      return _getSimbolsFromCache();
    }
  }

  /// Membaca data simbol terakhir yang berhasil disimpan di memori HP
  Future<List<SimbolModel>> _getSimbolsFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedData = prefs.getString(_cacheKey);
      
      if (cachedData != null) {
        final List<dynamic> data = jsonDecode(cachedData);
        return data.map((json) => SimbolModel.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }
}
