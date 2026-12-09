import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class BantuankuScreen extends StatefulWidget {
  final VoidCallback? onNavigateHome;
  final ValueChanged<int>? onNavigate;

  const BantuankuScreen({super.key, this.onNavigateHome, this.onNavigate});

  @override
  State<BantuankuScreen> createState() => _BantuankuScreenState();
}

class _BantuankuScreenState extends State<BantuankuScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  final List<ExpansibleController> _tileControllers =
      List.generate(11, (_) => ExpansibleController());

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation =
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut);
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _openTelegram() async {
    final Uri url = Uri.parse('https://t.me/Valeeearf');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka Telegram')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: const Text('BantuanKu',
            style: TextStyle(
                color: Color(0xFF333333),
                fontSize: 22,
                fontWeight: FontWeight.bold)),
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
                  Text('BantuanKu',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C74E3))),
                  SizedBox(height: 12),
                  Text(
                    'Selamat datang di Pusat Bantuan InkuSense. Aplikasi ini merupakan purwarupa (prototype) tahap awal yang dikembangkan untuk tujuan edukasi dan masih terus disempurnakan. Temukan panduan serta jawaban dari pertanyaan Anda di bawah ini, atau hubungi pengembang via Telegram apabila membutuhkan bantuan lebih lanjut.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14, color: Colors.black87, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // FAQ
            _buildAnimatedCard(
              index: 1,
              child: _buildFaqSection(),
            ),
            const SizedBox(height: 24),

            // Telegram Card
            _buildAnimatedCard(
              index: 2,
              child: _buildContactCard(),
            ),
            const SizedBox(height: 32),

            // Footer
            FadeTransition(
              opacity: _fadeAnimation,
              child: const Text(
                'Tidak menemukan jawaban yang Anda cari? Jangan ragu untuk menghubungi pengembang melalui Telegram.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.5),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),

      // BOTTOM NAVIGATION BAR
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF2B2B36),
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          child: BottomNavigationBar(
            backgroundColor: Colors.transparent,
            type: BottomNavigationBarType.fixed,
            showSelectedLabels: true,
            showUnselectedLabels: true,
            selectedItemColor: Colors.white,
            unselectedItemColor: Colors.grey,
            selectedLabelStyle: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.bold, height: 1.5),
            unselectedLabelStyle: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.normal, height: 1.5),
            elevation: 0,
            currentIndex: 2, // 2 untuk BantuanKu
            onTap: (index) {
              if (widget.onNavigate != null) {
                widget.onNavigate!(index);
              } else if (index == 0 && widget.onNavigateHome != null) {
                widget.onNavigateHome!();
              }
            },
            items: [
              _navItem(Icons.home_outlined, 'Beranda', false),
              _navItem(Icons.bar_chart_outlined, 'Riwayat', false),
              _navItem(Icons.help_outline, 'BantuanKu', true),
              _navItem(Icons.person_outline, 'Profil', false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFaqSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FAQ',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF333333)),
        ),
        const SizedBox(height: 16),
        _buildExpansionTile(0, 'Bagaimana cara menggunakan IsyaratKu?', [
          'Masuk ke menu IsyaratKu.',
          'Berikan izin kamera apabila diminta.',
          'Pastikan pencahayaan cukup.',
          'Arahkan satu tangan ke kamera.',
          'Lakukan gesture sesuai yang tersedia.',
          'Hasil akan muncul secara otomatis.',
        ]),
        _buildExpansionTile(1, 'Bagaimana cara menggunakan CaptionKu?', [
          'Masuk ke CaptionKu.',
          'Berikan izin mikrofon.',
          'Tekan tombol mikrofon.',
          'Mulai berbicara.',
          'Hasil akan muncul sebagai teks.',
        ]),
        _buildExpansionTile(2, 'Bagaimana cara menggunakan EkspresiKu?', [
          'Ketik pesan.',
          'Tekan tombol Putar.',
          'Aplikasi akan membacakan teks.',
        ]),
        _buildExpansionTile(3, 'Bagaimana cara menggunakan SimbolKu?', [
          'Pilih kategori.',
          'Pilih simbol.',
          'Simbol akan menyampaikan pesan.',
        ]),
        _buildExpansionTile(4, 'Bagaimana cara menggunakan IngatKu?', [
          'Pilih latihan.',
          'Jawab seluruh soal.',
          'Lihat hasil latihan.',
        ]),
        _buildExpansionTile(5, 'Bagaimana cara menggunakan JadwalKu?', [
          'Tambahkan aktivitas.',
          'Tentukan tanggal.',
          'Tentukan waktu.',
          'Simpan jadwal.',
        ]),
        _buildExpansionTile(
            6,
            'Mengapa IsyaratKu tidak mendeteksi gesture?',
            [
              'Kemungkinan disebabkan oleh:',
              '• Pencahayaan kurang.',
              '• Posisi tangan kurang jelas.',
              '• Gesture belum tersedia.',
              '• Kamera tidak fokus.',
            ],
            isList: false),
        _buildExpansionTile(
            7,
            'Mengapa CaptionKu kurang akurat?',
            [
              'Kemungkinan disebabkan oleh:',
              '• Lingkungan bising.',
              '• Mikrofon kurang jelas.',
              '• Pengucapan kurang jelas.',
            ],
            isList: false),
        _buildExpansionTile(
            8,
            'Bagaimana jika saya lupa password?',
            [
              'Gunakan menu Lupa Password pada halaman Login untuk melakukan reset password melalui email.',
            ],
            isList: false),
        _buildExpansionTile(
            9,
            'Apakah aplikasi membutuhkan internet?',
            [
              'Beberapa fitur dapat digunakan tanpa internet, sedangkan fitur akun dan sinkronisasi data memerlukan koneksi internet.',
            ],
            isList: false),
        _buildExpansionTile(
            10,
            'Sejauh mana keakuratan hasil deteksi pada aplikasi ini?',
            [
              'InkuSense saat ini masih berupa purwarupa (prototype) sederhana. Tingkat keakuratan deteksi pada fitur IsyaratKu dan CaptionKu dapat bervariasi, karena sangat dipengaruhi oleh faktor eksternal seperti kualitas kamera, kondisi pencahayaan, serta kejernihan suara yang ditangkap mikrofon perangkat Anda.',
            ],
            isList: false),
      ],
    );
  }

  Widget _buildExpansionTile(int index, String title, List<String> content,
      {bool isList = true}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          controller: _tileControllers[index],
          title: Text(
            title,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333)),
          ),
          iconColor: const Color(0xFF2C74E3),
          collapsedIconColor: Colors.grey,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          onExpansionChanged: (expanded) {
            if (expanded) {
              for (int i = 0; i < _tileControllers.length; i++) {
                if (i != index && _tileControllers[i].isExpanded) {
                  _tileControllers[i].collapse();
                }
              }
            }
          },
          children: [
            if (isList && content.length > 1)
              ...content.asMap().entries.map((entry) =>
                  _buildListBullet('${entry.key + 1}. ${entry.value}'))
            else
              ...content.map((text) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(text,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.black87, height: 1.5)),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildListBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 13, color: Colors.black87, height: 1.5))),
        ],
      ),
    );
  }

  Widget _buildContactCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2C74E3),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C74E3).withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.support_agent_rounded, size: 28, color: Colors.white),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Butuh Bantuan Lain?',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Jika kendala Anda belum teratasi, silakan hubungi pengembang melalui Telegram.',
            style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openTelegram,
              icon: const Icon(Icons.telegram, color: Color(0xFF2C74E3), size: 20),
              label: const Text(
                'Hubungi via Telegram',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C74E3),
                    fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedCard({required int index, required Widget child}) {
    final delay = index * 0.1;
    final animation = CurvedAnimation(
      parent: _animationController,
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

  BottomNavigationBarItem _navItem(IconData icon, String label, bool active) =>
      BottomNavigationBarItem(
        icon: Container(
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
              color: active ? const Color(0xFF2C74E3) : Colors.transparent,
              shape: BoxShape.circle),
          child:
              Icon(icon, color: active ? Colors.white : Colors.grey, size: 22),
        ),
        label: label,
      );
}
