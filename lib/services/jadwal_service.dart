import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class JadwalService {
  static final JadwalService _instance = JadwalService._internal();
  factory JadwalService() => _instance;
  JadwalService._internal();

  static const String _key = 'jadwalku_schedules';

  Future<void> saveSchedules(List<Map<String, dynamic>> schedules) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Convert DateTime to String for JSON encoding
    final List<Map<String, dynamic>> serializableSchedules = schedules.map((s) {
      final newMap = Map<String, dynamic>.from(s);
      if (newMap['dateTime'] is DateTime) {
        newMap['dateTime'] = (newMap['dateTime'] as DateTime).toIso8601String();
      }
      return newMap;
    }).toList();

    await prefs.setString(_key, jsonEncode(serializableSchedules));
  }

  Future<List<Map<String, dynamic>>> loadSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_key);
    if (data == null) return [];

    try {
      final List<dynamic> decoded = jsonDecode(data);
      return decoded.map((e) {
        final map = Map<String, dynamic>.from(e);
        if (map['dateTime'] != null && map['dateTime'] is String) {
          map['dateTime'] = DateTime.parse(map['dateTime']);
        }
        return map;
      }).toList();
    } catch (e) {
      return [];
    }
  }
}
