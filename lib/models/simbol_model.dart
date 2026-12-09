import 'package:flutter/material.dart';

class SimbolModel {
  final String id;
  final String title;
  final String category;
  final IconData icon;
  final String? imageUrl; // Untuk gambar jika suatu saat diperlukan

  const SimbolModel({
    required this.id,
    required this.title,
    required this.category,
    required this.icon,
    this.imageUrl,
  });
  factory SimbolModel.fromJson(Map<String, dynamic> json) {
    return SimbolModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? '',
      category: json['category'] ?? '',
      icon: _getIconData(json['icon_name']),
      imageUrl: json['image_url'],
    );
  }

  // Fungsi helper untuk memetakan string nama icon dari database ke IconData Flutter
  static IconData _getIconData(String? iconName) {
    switch (iconName) {
      case 'wb_sunny_outlined': return Icons.wb_sunny_outlined;
      case 'nights_stay_outlined': return Icons.nights_stay_outlined;
      case 'restaurant_outlined': return Icons.restaurant_outlined;
      case 'local_drink_outlined': return Icons.local_drink_outlined;
      case 'sentiment_satisfied_outlined': return Icons.sentiment_satisfied_outlined;
      case 'sentiment_dissatisfied_outlined': return Icons.sentiment_dissatisfied_outlined;
      case 'mood_bad_outlined': return Icons.mood_bad_outlined;
      case 'toys_outlined': return Icons.toys_outlined;
      case 'school_outlined': return Icons.school_outlined;
      case 'menu_book_outlined': return Icons.menu_book_outlined;
      case 'help_outline': return Icons.help_outline;
      case 'local_hospital_outlined': return Icons.local_hospital_outlined;
      default: return Icons.category_outlined; // Icon fallback
    }
  }
}

// Data lokal kategori yang tetap statis untuk tab kategori
final List<String> simbolCategories = [
  'Semua',
  'Makan',
  'Minum',
  'Emosi',
  'Aktivitas',
  'Sekolah',
  'Bantuan',
];
