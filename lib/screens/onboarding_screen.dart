import 'package:flutter/material.dart';
import 'auth/login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingData> _pages = const [
    _OnboardingData(
      // ✅ GAMBAR 1 — taruh file di: assets/images/onboarding_1.png
      // Ilustrasi: anak-anak di taman (screenshot kedua yang kamu kirim)
      imagePath: 'assets/images/onboarding_1.png',
      title: 'Selamat Datang di\nInkuSense',
      description:
          'Aplikasi yang dirancang agar bisa digunakan oleh siapa pun mudah, sederhana, dan mendukung berbagai kebutuhan pengguna.',
    ),
    _OnboardingData(
      // ✅ GAMBAR 2 — taruh file di: assets/images/onboarding_2.png
      // Ilustrasi: ruang kelas inklusif (screenshot ketiga yang kamu kirim)
      imagePath: 'assets/images/onboarding_2.png',
      title: 'Akses Lebih Mudah\ndengan Teknologi\nCerdas',
      description:
          'Aplikasi yang dirancang agar bisa digunakan oleh siapa pun mudah, sederhana, dan mendukung berbagai kebutuhan pengguna.',
    ),
    _OnboardingData(
      // ✅ GAMBAR 3 — taruh file di: assets/images/onboarding_3.png
      // Ilustrasi: belajar bersama dengan layar besar (screenshot keempat yang kamu kirim)
      imagePath: 'assets/images/onboarding_3.png',
      title: 'Belajar &\nBerkomunikasi\nTanpa Batas',
      description:
          'Dukung aktivitas belajar, interaksi, dan kemandirian pengguna melalui fitur yang adaptif dan inklusif.',
    ),
  ];

  void _goNext() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  void _goPrev() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _currentPage = i),
              itemBuilder: (_, i) => _OnboardingPage(data: _pages[i]),
            ),
          ),
          _DotsIndicator(count: _pages.length, current: _currentPage),
          const SizedBox(height: 12),
          _NavigationRow(
            currentPage: _currentPage,
            totalPages: _pages.length,
            onPrev: _goPrev,
            onNext: _goNext,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ─── Data Model ───────────────────────────────

class _OnboardingData {
  final String imagePath;
  final String title;
  final String description;

  const _OnboardingData({
    required this.imagePath,
    required this.title,
    required this.description,
  });
}

// ─── Halaman Onboarding ───────────────────────

class _OnboardingPage extends StatelessWidget {
  final _OnboardingData data;

  const _OnboardingPage({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipPath(
          clipper: _BottomCurveClipper(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.48,
            width: double.infinity,
            child: Image.asset(
              data.imagePath,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Text(
            data.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2563EB),
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            data.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF9CA3AF),
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Clipper Lengkungan Bawah ─────────────────

class _BottomCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 40);
    path.quadraticBezierTo(
      size.width / 2,
      size.height + 30,
      size.width,
      size.height - 40,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

// ─── Dots Indicator ───────────────────────────

class _DotsIndicator extends StatelessWidget {
  final int count;
  final int current;

  const _DotsIndicator({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final isActive = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF1A3A8C) : const Color(0xFFD1D5DB),
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

// ─── Navigasi Panah ───────────────────────────

class _NavigationRow extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _NavigationRow({
    required this.currentPage,
    required this.totalPages,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: currentPage > 0 ? onPrev : null,
            icon: Icon(
              Icons.arrow_back,
              color: currentPage > 0
                  ? const Color(0xFF6B7280)
                  : Colors.transparent,
            ),
          ),
          Container(width: 1, height: 24, color: const Color(0xFFE5E7EB)),
          IconButton(
            onPressed: onNext,
            icon: Icon(
              Icons.arrow_forward,
              color: currentPage < totalPages - 1
                  ? const Color(0xFF6B7280)
                  : const Color(0xFF2563EB),
            ),
          ),
        ],
      ),
    );
  }
}
