import 'package:flutter/material.dart';

class InformasikuScreen extends StatefulWidget {
  const InformasikuScreen({super.key});

  @override
  State<InformasikuScreen> createState() => _InformasikuScreenState();
}

class _InformasikuScreenState extends State<InformasikuScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  final List<Map<String, dynamic>> _features = [
    {
      'title': 'IsyaratKu',
      'subtitle': 'Penerjemah Bahasa Isyarat Berbasis AI',
      'description': 'IsyaratKu merupakan fitur utama InkuSense yang memanfaatkan teknologi Artificial Intelligence untuk mengenali bahasa isyarat SIBI dan BISINDO melalui kamera smartphone. Hasil pengenalan akan ditampilkan dalam bentuk teks sehingga membantu komunikasi antara pengguna bahasa isyarat dengan orang lain.',
      'benefits': [
        'Mengenali bahasa isyarat secara real-time.',
        'Mengubah gerakan tangan menjadi teks.',
        'Membantu komunikasi dan pembelajaran bahasa isyarat.'
      ],
      'notes': [
        'Performa dipengaruhi oleh pencahayaan dan posisi tangan.',
        'Hasil terbaik diperoleh ketika satu tangan terlihat jelas oleh kamera.',
        'Hanya mendukung gesture yang tersedia pada aplikasi.'
      ],
      'logo': 'assets/images/icon_isyarat.png',
      'isMainLogo': false,
    },
    {
      'title': 'EkspresiKu',
      'subtitle': 'Text-to-Speech',
      'description': 'EkspresiKu membantu pengguna menyampaikan pesan dengan mengubah teks menjadi suara menggunakan teknologi Text-to-Speech sehingga komunikasi menjadi lebih mudah.',
      'benefits': [
        'Mengubah teks menjadi suara.',
        'Membantu komunikasi pengguna tunawicara.',
        'Memudahkan penyampaian pesan kepada orang lain.'
      ],
      'notes': [
        'Menggunakan layanan Text-to-Speech bawaan perangkat Android.',
        'Kualitas suara dapat berbeda pada setiap perangkat.'
      ],
      'logo': 'assets/images/icon_ekspresi.png',
      'isMainLogo': false,
    },
    {
      'title': 'CaptionKu',
      'subtitle': 'Speech-to-Text',
      'description': 'CaptionKu mengubah suara atau percakapan menjadi teks secara otomatis sehingga membantu pengguna memahami komunikasi secara lebih mudah.',
      'benefits': [
        'Mengubah suara menjadi teks.',
        'Membantu komunikasi pengguna tunarungu.',
        'Menampilkan hasil transkripsi secara langsung.'
      ],
      'notes': [
        'Akurasi dipengaruhi oleh kondisi lingkungan.',
        'Gunakan suara yang jelas untuk hasil yang lebih optimal.'
      ],
      'logo': 'assets/images/icon_caption.png',
      'isMainLogo': false,
    },
    {
      'title': 'SimbolKu',
      'subtitle': 'Komunikasi Menggunakan Simbol',
      'description': 'SimbolKu menyediakan kumpulan simbol dan gambar sebagai media komunikasi alternatif yang membantu pengguna menyampaikan kebutuhan, keinginan, maupun perasaan dengan lebih mudah.',
      'benefits': [
        'Menyampaikan pesan melalui simbol visual.',
        'Membantu komunikasi nonverbal.',
        'Mempermudah interaksi sehari-hari.'
      ],
      'notes': [
        'Simbol yang tersedia disesuaikan dengan kebutuhan komunikasi pada aplikasi.',
        'Fitur akan terus dikembangkan dengan penambahan simbol baru.'
      ],
      'logo': 'assets/images/icon_simbol.png',
      'isMainLogo': false,
    },
    {
      'title': 'IngatKu',
      'subtitle': 'Latihan dan Pembelajaran',
      'description': 'IngatKu merupakan media pembelajaran interaktif yang dirancang untuk membantu melatih daya ingat, konsentrasi, dan kemampuan mengenali objek melalui kuis sederhana.',
      'benefits': [
        'Melatih daya ingat.',
        'Mengenalkan berbagai objek.',
        'Mendukung proses belajar mandiri.'
      ],
      'notes': [
        'Materi latihan disesuaikan dengan konten yang tersedia pada aplikasi.',
        'Tingkat kesulitan dapat berbeda pada setiap latihan.'
      ],
      'logo': 'assets/images/icon_ingat.png',
      'isMainLogo': false,
    },
    {
      'title': 'JadwalKu',
      'subtitle': 'Pengingat Aktivitas Harian',
      'description': 'JadwalKu membantu pengguna mengatur aktivitas harian melalui jadwal dan notifikasi pengingat sehingga kegiatan sehari-hari dapat dilakukan secara lebih teratur dan mandiri.',
      'benefits': [
        'Mengatur jadwal aktivitas harian.',
        'Memberikan pengingat otomatis.',
        'Membantu membangun rutinitas.'
      ],
      'notes': [
        'Notifikasi bergantung pada izin yang diberikan pengguna di perangkat Android.',
        'Pastikan izin notifikasi telah diaktifkan agar pengingat dapat berfungsi dengan baik.'
      ],
      'logo': 'assets/images/icon_jadwal.png',
      'isMainLogo': false,
    },
    {
      'title': 'Tentang InkuSense',
      'subtitle': '',
      'description': 'InkuSense merupakan aplikasi mobile berbasis Artificial Intelligence yang dirancang untuk membantu komunikasi dan aktivitas mandiri penyandang tunarungu, tunawicara, dan tunagrahita. Aplikasi ini menggabungkan teknologi AI dengan antarmuka yang sederhana agar mudah digunakan oleh berbagai kalangan.\n\nPerforma beberapa fitur berbasis AI dapat dipengaruhi oleh kondisi lingkungan, kualitas kamera, pencahayaan, dan kualitas suara yang diterima perangkat. InkuSense akan terus dikembangkan untuk memberikan pengalaman penggunaan yang lebih baik di masa mendatang.',
      'benefits': <String>[],
      'notes': <String>[],
      'logo': 'assets/images/logo_inkusense.png',
      'isMainLogo': true,
    }
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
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
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'InformasiKu',
          style: TextStyle(
            color: Color(0xFF4A4A4A),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        itemCount: _features.length,
        itemBuilder: (context, index) {
          return AnimatedFeatureCard(
            feature: _features[index],
            index: index,
            controller: _controller,
            totalItems: _features.length,
          );
        },
      ),
    );
  }
}

class AnimatedFeatureCard extends StatelessWidget {
  final Map<String, dynamic> feature;
  final int index;
  final AnimationController controller;
  final int totalItems;

  const AnimatedFeatureCard({
    super.key,
    required this.feature,
    required this.index,
    required this.controller,
    required this.totalItems,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate intervals for staggered animation
    final double step = 1.0 / totalItems;
    final double startInterval = index * step * 0.6; // 0.6 to compress the stagger start times
    final double endInterval = (startInterval + 0.4).clamp(0.0, 1.0);
    
    final Animation<double> slideAnimation = Tween<double>(begin: 80.0, end: 0.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval(startInterval, endInterval, curve: Curves.easeOutCubic),
      ),
    );

    final Animation<double> fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval(startInterval, endInterval, curve: Curves.easeIn),
      ),
    );

    final Animation<double> scaleAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval((startInterval + 0.1).clamp(0.0, 1.0), endInterval, curve: Curves.easeOutBack),
      ),
    );

    final bool isMainLogo = feature['isMainLogo'] == true;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, slideAnimation.value),
          child: Opacity(
            opacity: fadeAnimation.value,
            child: Card(
              margin: const EdgeInsets.only(bottom: 24),
              elevation: 4,
              shadowColor: Colors.black.withOpacity(0.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              color: Colors.white,
              surfaceTintColor: Colors.transparent, // Prevents MD3 tint
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Logo with scale and fade animation
                    Center(
                      child: Transform.scale(
                        scale: scaleAnimation.value,
                        child: isMainLogo
                            ? Image.asset(
                                feature['logo'],
                                width: 180,
                                fit: BoxFit.contain,
                              )
                            : Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2C74E3),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Image.asset(
                                  feature['logo'],
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.contain,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Title
                    Center(
                      child: Text(
                        feature['title'],
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF333333),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    
                    // Subtitle
                    if (feature['subtitle'].isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          feature['subtitle'],
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C74E3),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    
                    const SizedBox(height: 16),
                    
                    // Description
                    Text(
                      feature['description'],
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF4A4A4A),
                        height: 1.6,
                      ),
                      textAlign: TextAlign.justify,
                    ),
                    
                    // Benefits
                    if ((feature['benefits'] as List).isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Manfaat:',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...((feature['benefits'] as List<String>).map((benefit) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 6, right: 8),
                                child: Icon(Icons.check_circle, size: 16, color: Color(0xFF2C74E3)),
                              ),
                              Expanded(
                                child: Text(
                                  benefit,
                                  style: const TextStyle(fontSize: 14, color: Color(0xFF4A4A4A), height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList()),
                    ],
                    
                    // Notes
                    if ((feature['notes'] as List).isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Hal yang Perlu Diketahui:',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...((feature['notes'] as List<String>).map((note) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 6, right: 8),
                                child: Icon(Icons.info_outline, size: 16, color: Color(0xFFE5A93C)),
                              ),
                              Expanded(
                                child: Text(
                                  note,
                                  style: const TextStyle(fontSize: 14, color: Color(0xFF4A4A4A), height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList()),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
