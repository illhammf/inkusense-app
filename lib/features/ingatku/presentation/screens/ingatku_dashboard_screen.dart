import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/ingatku_provider.dart';
import 'ingatku_kategori_screen.dart';
import 'ingatku_kuis_screen.dart';

class IngatkuDashboardScreen extends StatefulWidget {
  const IngatkuDashboardScreen({super.key});

  @override
  State<IngatkuDashboardScreen> createState() => _IngatkuDashboardScreenState();
}

class _IngatkuDashboardScreenState extends State<IngatkuDashboardScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final provider = Provider.of<IngatkuProvider>(context, listen: false);
      provider.fetchData(); // Hanya fetch jika kosong, atau gunakan cache
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: Consumer<IngatkuProvider>(
          builder: (context, provider, child) {
            return Column(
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
                        'IngatKu',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 28,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const Spacer(),
                      // Indikator loading kecil saat sync background
                      if (provider.isLoading && provider.semuaData.isNotEmpty)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
                            onPressed: () => provider.fetchData(forceRefresh: true),
                            tooltip: 'Perbarui Data',
                          ),
                        ),
                    ],
                  ),
                ),
                
                if (provider.isLoading && provider.semuaData.isEmpty)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (provider.errorMessage != null && provider.semuaData.isEmpty)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.wifi_off, size: 64, color: Colors.grey),
                          const SizedBox(height: 16),
                          Text(
                            provider.errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () => provider.fetchData(forceRefresh: true),
                            child: const Text('Coba Lagi'),
                          )
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => provider.fetchData(forceRefresh: true),
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const Text(
                            'Pilih Mode',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                              color: Color(0xFF333333),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          _buildModeCard(
                            context,
                            title: '📖 Belajar',
                            description: 'Pelajari nama dan fungsi berbagai benda sebelum mengerjakan latihan.',
                            buttonText: 'Mulai Belajar',
                            color: const Color(0xFF2C74E3),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const IngatkuKategoriScreen()),
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                          _buildModeCard(
                            context,
                            title: '📝 Latihan',
                            description: 'Uji pemahaman melalui soal pilihan ganda.',
                            buttonText: 'Mulai Latihan',
                            color: const Color(0xFF0F174A),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const IngatkuKuisScreen()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildModeCard(
    BuildContext context, {
    required String title,
    required String description,
    required String buttonText,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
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
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: color,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF4A4A4A),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                buttonText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
