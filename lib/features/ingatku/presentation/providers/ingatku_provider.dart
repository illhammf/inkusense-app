import 'package:flutter/material.dart';
import '../../domain/entities/ingatku_entity.dart';
import '../../domain/repositories/ingatku_repository_interface.dart';

class IngatkuProvider with ChangeNotifier {
  final IngatkuRepositoryInterface repository;

  IngatkuProvider({required this.repository});

  List<IngatkuEntity> _semuaData = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<IngatkuEntity> get semuaData => _semuaData;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<IngatkuEntity> getDataByKategori(String kategori) {
    return _semuaData.where((e) => e.kategori == kategori).toList();
  }

  List<String> get kategoriList {
    final list = _semuaData.map((e) => e.kategori).toSet().toList();
    // Default fallback order if empty
    if (list.isEmpty) {
      return ['Peralatan Rumah', 'Peralatan Dapur & Makan', 'Peralatan Sekolah & Aksesoris', 'Peralatan Kebersihan & Mandi'];
    }
    return list;
  }

  Future<void> fetchData({bool forceRefresh = false}) async {
    // Jika data sudah ada dan tidak di-force, jangan load lagi
    if (_semuaData.isNotEmpty && !forceRefresh) return; 

    _isLoading = true;
    _errorMessage = null;
    
    // Hanya notify jika belum ada data agar tidak flicker
    if (_semuaData.isEmpty) {
      notifyListeners();
    }

    try {
      _semuaData = await repository.getSemuaData(forceRefresh: forceRefresh);
    } catch (e) {
      _errorMessage = e.toString().replaceAll("Exception: ", "");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Melakukan update data diam-diam di latar belakang
  Future<void> syncBackground() async {
    try {
      final newData = await repository.getSemuaData(forceRefresh: true);
      if (newData.isNotEmpty) {
        _semuaData = newData;
        notifyListeners();
      }
    } catch (e) {
      // Abaikan error saat sync di background
    }
  }
}
