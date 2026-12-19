import 'package:flutter/material.dart';
import 'ekspresiku_screen.dart';
import 'captionku_screen.dart';
import 'jadwalku_screen.dart';
import '../features/ingatku/presentation/screens/ingatku_dashboard_screen.dart';
import 'profile_screen.dart';
import 'riwayat_screen.dart';
import 'bantuanku_screen.dart';
import '../pages/simbolku_page.dart';
import '../features/isyaratku/screens/isyaratku_screen.dart';
import 'package:flutter/services.dart';
import 'informasiku_screen.dart';
import '../services/profile_service.dart';
import '../services/backend_status.dart';
import '../models/child_profile.dart';
import '../services/child_gate.dart';
import 'child_gate_screen.dart';

class HomeScreen extends StatefulWidget {
  final String nama;

  /// Pemeriksaan anak aktif di latar belakang (dari gerbang anak). Bila
  /// selesai dengan daftar anak, anak aktif sudah tidak ada: alur pemilihan
  /// dibuka lagi.
  final Future<List<ChildProfile>?>? activeChildCheck;

  const HomeScreen({super.key, required this.nama, this.activeChildCheck});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.activeChildCheck?.then(_onActiveChildChecked);
  }

  void _onActiveChildChecked(List<ChildProfile>? children) {
    if (children == null || !mounted) return;
    // Hanya bila Home sedang tampil; bila pengguna sudah membuka fitur lain,
    // pilihan yang sudah dihapus membuat simpan riwayat meminta profil anak.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Profil anak aktif tidak ditemukan lagi. Silakan pilih ulang.'),
      behavior: SnackBarBehavior.floating,
    ));
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ChildGateScreen(
        nama: widget.nama,
        mode: ChildGateMode.afterLogin,
        preloaded: children,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    // -----------------------------------------------------------
    // KUMPULAN PATH GAMBAR - Ganti nama file di sini sesuai asetmu
    // -----------------------------------------------------------
    const String pathLogo = 'assets/images/logo_inkusense.png';
    const String pathHeroBanner = 'assets/images/logo_inkusense.png'; // Menampilkan logo di kotak biru

    // Path Icon Menu (Jika ingin menggunakan gambar PNG/SVG sendiri)
    const String iconEkspresi = 'assets/images/icon_ekspresi.png';
    const String iconCaption = 'assets/images/icon_caption.png';
    const String iconIsyarat = 'assets/images/icon_isyarat.png';
    const String iconIngat = 'assets/images/icon_ingat.png';
    const String iconSimbol = 'assets/images/icon_simbol.png';
    const String iconJadwal = 'assets/images/icon_jadwal.png';
    // -----------------------------------------------------------
    
    final Map<String, dynamic> userMeta =
        BackendStatus.isSupabaseAvailable
            ? ProfileService().getUserMetadata()
            : {};

    final String avatarUrl =
        userMeta['avatar_url']?.toString() ?? '';

    final String fullName =
        userMeta['full_name']?.toString().isNotEmpty == true
            ? userMeta['full_name'].toString()
            : widget.nama;

    final String finalAvatarPath = avatarUrl.isNotEmpty
        ? avatarUrl
        : 'assets/images/avatar_user.png';

    // Menggunakan MediaQuery untuk responsive
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 360 ? 16.0 : 24.0;

    // Jika index == 1 (Riwayat), tampilkan RiwayatScreen
    if (_currentIndex == 1) {
      return RiwayatScreen(
        onNavigateHome: () {
          setState(() {
            _currentIndex = 0;
          });
        },
        onNavigate: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      );
    }

    // Jika index == 2 (BantuanKu), tampilkan BantuankuScreen
    if (_currentIndex == 2) {
      return BantuankuScreen(
        onNavigateHome: () {
          setState(() {
            _currentIndex = 0;
          });
        },
        onNavigate: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      );
    }

    // Jika index == 3 (Profile), tampilkan ProfileScreen langsung
    if (_currentIndex == 3) {
      return ProfileScreen(
        onNavigateHome: () {
          setState(() {
            _currentIndex = 0;
          });
        },
        onNavigate: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9), // Warna background abu-abu sangat terang
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // 1. TOP BAR
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Image.asset(
                      pathLogo,
                      filterQuality: FilterQuality.high,
                      width: screenWidth < 360 ? 180 : 220,
                      height: screenWidth < 360 ? 55 : 75,
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                      errorBuilder: (context, error, stackTrace) =>
                          const Text('InkuSense', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blue)),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      SystemNavigator.pop();
                    },
                    icon: const Icon(Icons.logout_outlined, size: 28, color: Colors.black87),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 2. GREETING SECTION
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Image.asset(
                      finalAvatarPath,
                      filterQuality: FilterQuality.high,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const CircleAvatar(
                        radius: 25,
                        backgroundColor: Color(0xFFE0E7FF),
                        child: Icon(Icons.person, color: Color(0xFF3B82F6), size: 30),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Flexible(
                    child: Text(
                      'Hi, $fullName!',
                      style: TextStyle(
                        fontSize: screenWidth < 360 ? 18 : 22,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF333333),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Selamat datang di InkuSense',
                style: TextStyle(
                  color: Color(0xFF4A4A4A), 
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              // 3. BANNER UTAMA (HERO)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(screenWidth < 360 ? 14 : 20),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C74E3), // Warna biru sesuai desain
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Image.asset(
                        pathHeroBanner,
                        filterQuality: FilterQuality.high,
                        height: screenWidth < 360 ? 90 : 120,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.image,
                                color: Colors.white, size: 60),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kenali fitur utama\nInkluSense untuk\nmemudahkan komunikasi\ndan aktivitas harian.',
                            style: TextStyle(
                              color: Colors.white, 
                              fontSize: screenWidth < 360 ? 10 : 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const InformasikuScreen(),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black, // Tombol hitam
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              minimumSize: const Size(0, 36),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: const Text('Lihat Selengkapnya',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // 4. GRID FITUR
              const Text(
                'Fitur',
                style: TextStyle(
                  fontSize: 24, 
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4A4A4A),
                ),
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  // Responsive grid: ukuran icon menyesuaikan lebar layar
                  final itemWidth = (constraints.maxWidth - 32) / 3;
                  final itemHeight = itemWidth * 1.25;
                  return GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    mainAxisSpacing: 24,
                    crossAxisSpacing: 16,
                    childAspectRatio: itemWidth / itemHeight,
                    children: [
                      _buildMenuImage('IsyaratKu', iconIsyarat, context),
                      _buildMenuImage('CaptionKu', iconCaption, context),
                      _buildMenuImage('Ekspresiku', iconEkspresi, context),
                      _buildMenuImage('IngatKu', iconIngat, context),
                      _buildMenuImage('SimbolKu', iconSimbol, context),
                      _buildMenuImage('JadwalKu', iconJadwal, context),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
      
      // 5. BOTTOM NAVIGATION BAR
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF2B2B36), // Warna gelap abu-abu kehitaman
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.grey,
          selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, height: 1.5),
          unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal, height: 1.5),
          elevation: 0,
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          items: [
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _currentIndex == 0 ? const Color(0xFF2C74E3) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.home_outlined, color: _currentIndex == 0 ? Colors.white : Colors.grey, size: 22),
              ),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _currentIndex == 1 ? const Color(0xFF2C74E3) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.bar_chart_outlined, color: _currentIndex == 1 ? Colors.white : Colors.grey, size: 22),
              ),
              label: 'Riwayat',
            ),
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _currentIndex == 2 ? const Color(0xFF2C74E3) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.help_outline, color: _currentIndex == 2 ? Colors.white : Colors.grey, size: 22),
              ),
              label: 'BantuanKu',
            ),
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _currentIndex == 3 ? const Color(0xFF2C74E3) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_outline, color: _currentIndex == 3 ? Colors.white : Colors.grey, size: 22),
              ),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }

  // Widget Helper untuk Menu dengan Gambar Aset
  Widget _buildMenuImage(String label, String imagePath, BuildContext context) {
    void onTapAction() {
      if (label == 'Ekspresiku') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const EkspresikuScreen()),
        );
      } else if (label == 'CaptionKu') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CaptionkuScreen()),
        );
      } else if (label == 'JadwalKu') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const JadwalkuScreen()),
        );
      } else if (label == 'SimbolKu') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SimbolkuPage()),
        );
      } else if (label == 'IngatKu') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const IngatkuDashboardScreen()),
        );
      } else if (label == 'IsyaratKu') {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const IsyaratkuScreen()),
        );
      } else {
        // TODO: Navigasi ke halaman fitur lain nanti
      }
    }

    return GestureDetector(
      onTap: onTapAction,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: AspectRatio(
              aspectRatio: 1,
              child: Ink(
                decoration: BoxDecoration(
                  color: const Color(0xFF2C74E3), // Biru sama dengan hero banner
                  borderRadius: BorderRadius.circular(20),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onTapAction,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Image.asset(
                      imagePath,
                      filterQuality: FilterQuality.high,
                      fit: BoxFit.scaleDown,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.category, color: Colors.white, size: 30),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12, 
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
