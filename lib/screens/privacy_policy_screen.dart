import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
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
        title: const Text('Kebijakan Privasi',
            style: TextStyle(
                color: Color(0xFF333333),
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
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
              child: const Column(
                children: [
                  Text('Kebijakan Privasi',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C74E3))),
                  SizedBox(height: 12),
                  Text(
                    'Privasi pengguna merupakan salah satu prioritas utama InkuSense. Halaman ini menjelaskan jenis informasi yang dikumpulkan, tujuan penggunaannya, cara penyimpanan data, serta komitmen kami dalam menjaga keamanan informasi pengguna.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14, color: Colors.black87, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Card 1 - Informasi yang Dikumpulkan
            _buildAnimatedCard(
              index: 1,
              child: _buildSectionCard(
                title: 'Informasi yang Dikumpulkan',
                icon: Icons.data_usage_outlined,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'InkuSense hanya mengumpulkan informasi yang diperlukan agar aplikasi dapat berjalan dengan baik.\n\nInformasi yang dapat dikumpulkan meliputi:',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    _buildListBullet('Nama pengguna.'),
                    _buildListBullet('Alamat email.'),
                    _buildListBullet(
                        'Riwayat penggunaan fitur yang tersimpan pada akun.'),
                    _buildListBullet(
                        'Informasi perangkat yang diperlukan untuk mendukung fungsi aplikasi.'),
                    const SizedBox(height: 12),
                    const Text(
                      'Aplikasi tidak mengumpulkan informasi pribadi di luar kebutuhan operasional aplikasi.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 2 - Penggunaan Informasi
            _buildAnimatedCard(
              index: 2,
              child: _buildSectionCard(
                title: 'Penggunaan Informasi',
                icon: Icons.analytics_outlined,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Informasi yang dikumpulkan digunakan untuk:',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    _buildListBullet('Mengelola akun pengguna.'),
                    _buildListBullet('Menyimpan riwayat penggunaan aplikasi.'),
                    _buildListBullet('Menampilkan informasi profil pengguna.'),
                    _buildListBullet(
                        'Meningkatkan kualitas layanan dan performa aplikasi.'),
                    _buildListBullet(
                        'Membantu proses pengembangan fitur di masa mendatang.'),
                    const SizedBox(height: 12),
                    const Text(
                      'Informasi pengguna tidak digunakan untuk tujuan pemasaran tanpa persetujuan pengguna.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 3 - Pemrosesan & Penyimpanan Data
            _buildAnimatedCard(
              index: 3,
              child: _buildSectionCard(
                title: 'Pemrosesan & Penyimpanan Data',
                icon: Icons.memory_outlined,
                content: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Privasi AI (Pemrosesan Lokal):\nKami TIDAK PERNAH merekam, menyimpan, atau mengirimkan rekaman video wajah maupun suara Anda ke server kami. Seluruh pemrosesan kecerdasan buatan dilakukan 100% secara lokal di perangkat Anda.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Penyimpanan Cloud:\nData profil (nama, email) disimpan menggunakan layanan Supabase yang dilindungi dengan mekanisme keamanan standar industri.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 4 - Izin Aplikasi & Alarm
            _buildAnimatedCard(
              index: 4,
              child: _buildSectionCard(
                title: 'Izin Aplikasi & Alarm',
                icon: Icons.phonelink_setup_outlined,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Untuk menjalankan fitur InkuSense, kami memerlukan izin perangkat:',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    _buildListBullet('Kamera untuk mendeteksi bahasa isyarat.'),
                    _buildListBullet('Mikrofon untuk fitur Speech-to-Text.'),
                    _buildListBullet('Alarm Tepat Waktu (USE_EXACT_ALARM) khusus untuk fitur JadwalKu, agar pengingat berbunyi tepat pada waktunya secara presisi.'),
                    const SizedBox(height: 12),
                    const Text(
                      'Seluruh izin hanya digunakan secara ketat sesuai fungsi yang tersedia.',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 5 - Keamanan Data
            _buildAnimatedCard(
              index: 5,
              child: _buildSectionCard(
                title: 'Keamanan Data',
                icon: Icons.security_outlined,
                content: const Text(
                  'InkuSense berupaya menjaga keamanan informasi pengguna dengan menerapkan mekanisme penyimpanan data yang sesuai.\n\nMeskipun demikian, tidak ada sistem yang dapat menjamin keamanan secara mutlak. Oleh karena itu, pengguna juga disarankan untuk menjaga kerahasiaan akun dan informasi login masing-masing.',
                  style: TextStyle(
                      fontSize: 14, color: Colors.black87, height: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card Baru - Layanan Pihak Ketiga
            _buildAnimatedCard(
              index: 6,
              child: _buildSectionCard(
                title: 'Layanan Pihak Ketiga',
                icon: Icons.api_outlined,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aplikasi kami menggunakan layanan pihak ketiga berikut untuk beroperasi:',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    _buildListBullet('Google Play Services'),
                    _buildListBullet('Supabase Auth (Otentikasi)'),
                    _buildListBullet('Flutter Text-to-Speech (Google TTS)'),
                  ],
                ),
              ),
            ),

            // Card 6 - Hak Pengguna
            _buildAnimatedCard(
              index: 6,
              child: _buildSectionCard(
                title: 'Hak Pengguna',
                icon: Icons.gavel_outlined,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pengguna memiliki hak untuk:',
                      style: TextStyle(
                          fontSize: 14, color: Colors.black87, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    _buildListBullet('Melihat informasi akun.'),
                    _buildListBullet('Memperbarui informasi profil.'),
                    _buildListBullet(
                        'Menghapus akun sesuai mekanisme yang tersedia.'),
                    _buildListBullet(
                        'Menghubungi pengembang apabila memiliki pertanyaan mengenai data pribadi.'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Card 7 - Perubahan Kebijakan Privasi
            _buildAnimatedCard(
              index: 7,
              child: _buildSectionCard(
                title: 'Perubahan Kebijakan Privasi',
                icon: Icons.update_outlined,
                content: const Text(
                  'Kebijakan Privasi ini dapat diperbarui sewaktu-waktu apabila terdapat perubahan pada layanan maupun fitur aplikasi.\n\nVersi terbaru akan selalu tersedia pada halaman ini sehingga pengguna dapat mengetahui informasi kebijakan yang berlaku.',
                  style: TextStyle(
                      fontSize: 14, color: Colors.black87, height: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Footer
            FadeTransition(
              opacity: _fadeAnimation,
              child: const Column(
                children: [
                  Text('Terakhir diperbarui\nJuli 2026',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          height: 1.5)),
                  SizedBox(height: 16),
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

  Widget _buildListBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6.0),
            child: Icon(Icons.circle, size: 6, color: Color(0xFF2C74E3)),
          ),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 14, color: Colors.black87, height: 1.5))),
        ],
      ),
    );
  }
}
