import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ingatku_model.dart';

abstract class IngatkuLocalDataSource {
  Future<List<IngatkuModel>> getCachedData();
  Future<void> cacheData(List<IngatkuModel> data);
}

class IngatkuLocalDataSourceImpl implements IngatkuLocalDataSource {
  static const String cacheKey = 'CACHED_INGATKU_DATA';
  final SharedPreferences sharedPreferences;

  IngatkuLocalDataSourceImpl({required this.sharedPreferences});

  @override
  Future<void> cacheData(List<IngatkuModel> data) async {
    final List<Map<String, dynamic>> jsonList = data.map((e) => e.toJson()).toList();
    final String jsonString = jsonEncode(jsonList);
    await sharedPreferences.setString(cacheKey, jsonString);
  }

  @override
  Future<List<IngatkuModel>> getCachedData() async {
    final String? jsonString = sharedPreferences.getString(cacheKey);
    if (jsonString != null) {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList.map((e) => IngatkuModel.fromJson(e)).toList();
    }
    return [];
  }
}
