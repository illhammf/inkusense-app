import 'package:flutter/material.dart';

class TentangInkusenseScreen extends StatefulWidget {
  const TentangInkusenseScreen({super.key});

  @override
  State<TentangInkusenseScreen> createState() => _TentangInkusenseScreenState();
}

class _TentangInkusenseScreenState extends State<TentangInkusenseScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('Tentang InkuSense',
            style: TextStyle(
                color: Color(0xFF333333),
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF333333), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          children: [
            // Header
            FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  children: [
                    Image.asset('assets/images/logo_inkusense.png',
                        width: 100, height: 100),
                    const SizedBox(height: 16),
                    const Text('Tentang InkuSense',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C74E3))),
                    const SizedBox(height: 12),
                    const Text(
                      'InkuSense merupakan aplikasi mobile berbasis Artificial Intelligence (AI) yang dikembangkan untuk membantu komunikasi dan aktivitas mandiri penyandang tunarungu, tunawicara, dan tunagrahita. Aplikasi ini menghadirkan berbagai solusi berbasis teknologi untuk mendukung komunikasi yang lebih mudah, mandiri, dan inklusif melalui antarmuka yang sederhana serta mudah digunakan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Card 1 - Tentang Aplikasi
            _buildAnimatedCard(
              index: 1,
              child: _buildSectionCard(
                title: 'Tentang Aplikasi',
                icon: Icons.info_outline,
                content: const Text(
                  'InkuSense adalah aplikasi edukasi dan aksesibilitas sederhana yang dilengkapi dengan 6 fitur interaktif (IsyaratKu, EkspresiKu, CaptionKu, SimbolKu, IngatKu, dan JadwalKu). Aplikasi ini dibangun menggunakan framework Flutter dan ditenagai oleh model Machine Learning TensorFlow Lite untuk mendeteksi gestur tangan secara waktu nyata (real-time).',
                  style: TextStyle(
                      fontSize: 14, color: Colors.black87, height: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 2 - Informasi Aplikasi
            _buildAnimatedCard(
              index: 2,
              child: _buildSectionCard(
                title: 'Informasi Aplikasi',
                icon: Icons.app_settings_alt_outlined,
                content: Column(
                  children: [
                    _buildInfoRow('Nama Aplikasi', 'InkuSense'),
                    _buildInfoRow('Versi', 'v1.0.0'),
                    _buildInfoRow('Platform', 'Android'),
                    _buildInfoRow('Kategori', 'Pendidikan & Teknologi Asistif'),
                    _buildInfoRow('Bahasa', 'Indonesia', isLast: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 3 - Pengembang
            _buildAnimatedCard(
              index: 3,
              child: _buildSectionCard(
                title: 'Pengembang',
                icon: Icons.code,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Tim Pengembang', 'InkuSense Project'),
                    _buildInfoRow('Tahun Rilis', '2026'),
                    _buildInfoRow('Hak Cipta', '© InkuSense Project', isLast: true),
                    const SizedBox(height: 12),
                    const Text(
                      'Aplikasi ini dikembangkan sebagai bagian dari penelitian akademik untuk mendukung pemanfaatan teknologi Artificial Intelligence dalam menciptakan solusi yang lebih inklusif bagi penyandang disabilitas.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 4 - Teknologi yang Digunakan
            _buildAnimatedCard(
              index: 4,
              child: _buildSectionCard(
                title: 'Teknologi yang Digunakan',
                icon: Icons.memory,
                content: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildChip('Flutter'),
                    _buildChip('Dart'),
                    _buildChip('TensorFlow Lite'),
                    _buildChip('MediaPipe Hands'),
                    _buildChip('Artificial Intelligence (AI)'),
                    _buildChip('Android SDK'),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Footer
            FadeTransition(
              opacity: _fadeAnimation,
              child: const Column(
                children: [
                  Text('InkuSense v1.0.0',
                      style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                          fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('© 2026 InkuSense.\nSeluruh hak cipta dilindungi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey, fontSize: 12, height: 1.5)),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedCard({required int index, required Widget child}) {
    final delay = index * 0.1;
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(delay.clamp(0.0, 1.0), 1.0, curve: Curves.easeOut),
    );

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero)
            .animate(animation),
        child: child,
      ),
    );
  }

  Widget _buildSectionCard(
      {required String title,
      required IconData icon,
      required Widget content}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: const Color(0xFF2C74E3), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          content,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(fontSize: 14, color: Colors.black54)),
          ),
          const Text(':',
              style: TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF333333))),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2C74E3).withOpacity(0.2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFF2C74E3),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
