import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tutorial_isyarat_model.dart';

class TutorialIsyaratService {
  SupabaseClient get _supabase => SupabaseService().client;
  static const String _cacheKey = 'tutorial_isyaratku_cache';

  Future<List<TutorialIsyaratModel>> getTutorials(String tipeIsyarat) async {
    try {
      // Ambil data dari tabel tutorial_isyaratku_data berdasarkan tipe_isyarat
      final response = await _supabase
          .from('tutorial_isyaratku_data')
          .select()
          .eq('tipe_isyarat', tipeIsyarat)
          .order('id', ascending: true);

      final tutorials = (response as List<dynamic>)
          .map((item) => TutorialIsyaratModel.fromJson(item as Map<String, dynamic>))
          .toList();

      // Simpan ke cache lokal
      await _cacheTutorials(tipeIsyarat, tutorials);

      return tutorials;
    } catch (e) {
      print('Gagal mengambil tutorial dari Supabase: $e');
      // Jika offline atau error, ambil dari cache
      return await _getCachedTutorials(tipeIsyarat);
    }
  }

  Future<void> _cacheTutorials(String tipe, List<TutorialIsyaratModel> tutorials) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = tutorials.map((t) => t.toJson()).toList();
      await prefs.setString('${_cacheKey}_$tipe', jsonEncode(jsonList));
    } catch (e) {
      print('Gagal menyimpan cache tutorial: $e');
    }
  }

  Future<List<TutorialIsyaratModel>> _getCachedTutorials(String tipe) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheString = prefs.getString('${_cacheKey}_$tipe');
      if (cacheString != null) {
        final List<dynamic> jsonList = jsonDecode(cacheString);
        return jsonList.map((item) => TutorialIsyaratModel.fromJson(item)).toList();
      }
    } catch (e) {
      print('Gagal mengambil cache tutorial: $e');
    }
    return [];
  }
}
