import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../services/riwayat_service.dart';

class ResultScreen extends StatelessWidget {
  final int score;
  final int totalQuestions;
  final VoidCallback onPlayAgain;

  const ResultScreen({
    super.key,
    required this.score,
    required this.totalQuestions,
    required this.onPlayAgain,
  });

  @override
  Widget build(BuildContext context) {
    // Hitung persentase skor (skala 0 - 100)
    final double percentage = (score / totalQuestions) * 100;
    final int finalScore = percentage.round();
    
    // Tentukan pesan dan ikon berdasarkan skor
    final bool isPassed = finalScore >= 70;
    final String titleText = isPassed ? 'Luar Biasa!' : 'Tetap Semangat!';
    final Color scoreColor = isPassed ? const Color(0xFF2C74E3) : const Color(0xFFFF9EAA);

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F174A), Color(0xFF2C74E3)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                titleText,
                style: GoogleFonts.lilitaOne(
                  fontSize: isPassed ? 56 : 42,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
                textAlign: TextAlign.center,
              ).animate().fadeIn(duration: 600.ms).scale(curve: Curves.easeOutBack),
              
              if (!isPassed)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0, left: 24, right: 24),
                  child: const Text(
                    'Jangan menyerah! Terus berlatih agar ingatanmu semakin tajam ya 😊',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, color: Colors.white70),
                  ).animate(delay: 200.ms).fadeIn(),
                ),

              const SizedBox(height: 40),
              
              // Score Circle
              Container(
                padding: const EdgeInsets.all(50),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withOpacity(0.15),
                      blurRadius: 40,
                      spreadRadius: 20,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      'Skor',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                    ),
                    Text(
                      '$finalScore',
                      style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: scoreColor),
                    ),
                  ],
                ),
              ).animate(delay: 400.ms).fadeIn().slideY(begin: 0.2, end: 0, curve: Curves.easeOutBack),
              
              const SizedBox(height: 80),
              
              // Play Again Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: ElevatedButton(
                  onPressed: onPlayAgain,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA5F4A5), // Light green
                    foregroundColor: const Color(0xFF0F174A), // Dark blue text
                    minimumSize: const Size(double.infinity, 64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(32),
                    ),
                    elevation: 8,
                  ),
                  child: const Text(
                    'Ambil Ulang',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ),
              ).animate(delay: 800.ms).fadeIn().scale(),
              
              const SizedBox(height: 24),
              
              // Save to History Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: ElevatedButton(
                  onPressed: () async {
                    await RiwayatService().addRiwayat(
                      fitur: 'IngatKu',
                      judul: 'Menyelesaikan kuis',
                      deskripsi: 'Mendapatkan skor $finalScore (Skala 100)',
                      status: 'Selesai',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Skor berhasil disimpan ke Riwayat!')),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF333333),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(32),
                    ),
                    elevation: 8,
                  ),
                  child: const Text(
                    'Simpan ke Histori',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
              ).animate(delay: 900.ms).fadeIn().scale(),
              
              const SizedBox(height: 24),
              
              // Back to Home
              TextButton(
                onPressed: () => Navigator.pop(context), // Pop ResultScreen (goes to home)
                child: const Text(
                  'Ke Home',
                  style: TextStyle(
                    color: Colors.white, 
                    fontSize: 18, 
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ).animate(delay: 1000.ms).fadeIn(),
            ],
          ),
        ),
      ),
    );
  }
}
