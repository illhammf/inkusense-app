import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DictionaryService {
  // Singleton pattern agar tidak load API berulang kali
  static final DictionaryService _instance = DictionaryService._internal();
  factory DictionaryService() => _instance;
  DictionaryService._internal();

  List<String> _dictionary = [];
  bool _isLoaded = false;
  final String _cacheKey = 'isyaratku_kamus_cache';

  /// Memuat kamus ke dalam memori aplikasi (Offline-First)
  Future<void> loadDictionary() async {
    if (_isLoaded) return;
    
    try {
      // 1. Coba load dari Cache
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getStringList(_cacheKey);
      
      if (cachedData != null && cachedData.isNotEmpty) {
        _dictionary = cachedData;
        _isLoaded = true;
        _syncBackground(); // Sync diam-diam di background
        return;
      }

      // 2. Jika Cache kosong, fetch dari Supabase
      await _fetchFromSupabaseAndCache();
    } catch (e) {
      debugPrint('Gagal memuat kamus: $e');
    }
  }

  Future<void> _syncBackground() async {
    try {
      await _fetchFromSupabaseAndCache();
    } catch (e) {
      // Abaikan error saat background sync agar tidak mengganggu UI
    }
  }

  Future<void> _fetchFromSupabaseAndCache() async {
    try {
      final supabase = Supabase.instance.client;
      // Ambil seluruh kata dari tabel isyaratku_kamus
      final response = await supabase.from('isyaratku_kamus').select('kata');
      
      final List<String> fetchedWords = (response as List)
          .map((item) => item['kata'] as String)
          .toList();
          
      if (fetchedWords.isNotEmpty) {
        _dictionary = fetchedWords;
        _isLoaded = true;
        
        // Simpan ke cache
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_cacheKey, _dictionary);
      }
    } catch (e) {
      debugPrint('Gagal mengambil kamus dari Supabase: $e');
      rethrow;
    }
  }

  /// Mencari saran kata berdasarkan awalan huruf (prefix)
  /// Mengembalikan maksimal 5 kata.
  List<String> getSuggestions(String prefix) {
    if (!_isLoaded) {
      return [];
    }

    if (prefix.trim().isEmpty) {
      return [];
    }

    final query = prefix.toUpperCase();
    
    final results = _dictionary
        .where((word) => word.toUpperCase().startsWith(query))
        .take(5)
        .toList();

    return results;
  }
}
