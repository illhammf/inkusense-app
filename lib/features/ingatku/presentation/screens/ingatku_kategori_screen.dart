import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/ingatku_provider.dart';
import 'ingatku_belajar_screen.dart';

class IngatkuKategoriScreen extends StatelessWidget {
  const IngatkuKategoriScreen({super.key});

  IconData _getIconForKategori(String kategori) {
    if (kategori.contains('Rumah')) return Icons.home_rounded;
    if (kategori.contains('Sekolah')) return Icons.school_rounded;
    if (kategori.contains('Dapur')) return Icons.restaurant_rounded;
    if (kategori.contains('Kebersihan')) return Icons.cleaning_services_rounded;
    return Icons.category_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0F174A),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF333333),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Kembali',
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'Kategori Belajar',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            
            Expanded(
              child: Consumer<IngatkuProvider>(
                builder: (context, provider, child) {
                  final kategoriList = provider.kategoriList;
                  
                  if (kategoriList.isEmpty && provider.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (kategoriList.isEmpty) {
                    return const Center(child: Text('Data tidak tersedia'));
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: kategoriList.length,
                    itemBuilder: (context, index) {
                      final kategori = kategoriList[index];
                      final count = provider.getDataByKategori(kategori).length;
                      return _buildKategoriCard(context, provider, kategori, count);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKategoriCard(BuildContext context, IngatkuProvider provider, String kategori, int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2C74E3).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getIconForKategori(kategori),
              color: const Color(0xFF2C74E3),
              size: 32,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kategori,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count Benda',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF777777),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final items = provider.getDataByKategori(kategori);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => IngatkuBelajarScreen(
                    kategori: kategori,
                    items: items,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2C74E3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: const Text(
              'Mulai',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        ],
      ),
    );
  }
}
