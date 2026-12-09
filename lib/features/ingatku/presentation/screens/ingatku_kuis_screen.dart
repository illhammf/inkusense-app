import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/ingatku_entity.dart';
import '../providers/ingatku_provider.dart';
import '../widgets/question_card.dart';
import '../widgets/option_button.dart';
import 'result_screen.dart';

class IngatkuKuisScreen extends StatefulWidget {
  const IngatkuKuisScreen({super.key});

  @override
  State<IngatkuKuisScreen> createState() => _IngatkuKuisScreenState();
}

class _IngatkuKuisScreenState extends State<IngatkuKuisScreen> {
  List<IngatkuEntity> _currentQuestions = [];
  int _currentIndex = 0;
  int _score = 0;
  bool _isLoading = true;

  final int _totalQuestions = 10; // Jumlah soal tiap sesi main

  @override
  void initState() {
    super.initState();
    _loadAndPrepareQuestions();
  }

  void _loadAndPrepareQuestions() {
    final provider = Provider.of<IngatkuProvider>(context, listen: false);
    
    // Copy list to avoid modifying the original provider data
    List<IngatkuEntity> questions = List.from(provider.semuaData);
    
    if (questions.isNotEmpty) {
      questions.shuffle();
      setState(() {
        // Ambil sejumlah _totalQuestions atau sebanyak data yang ada jika kurang dari 10
        final takeCount = questions.length < _totalQuestions ? questions.length : _totalQuestions;
        _currentQuestions = questions.take(takeCount).toList();
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _checkAnswer(String selectedOption) {
    final currentQ = _currentQuestions[_currentIndex];
    
    if (selectedOption == currentQ.jawabanBenar) {
      // Jawaban Benar
      setState(() {
        _score++;
      });
      _goToNextQuestion();
    } else {
      // Jawaban Salah - Tampilkan Dialog Motivasi
      _showMotivationDialog();
    }
  }

  void _goToNextQuestion() {
    final takeCount = _currentQuestions.length;
    if (_currentIndex < takeCount - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      _navigateToResult();
    }
  }

  void _showMotivationDialog() {
    final motivations = ["Yakin nih?", "Coba lihat lagi 😊", "Ayo perhatikan gambarnya!"];
    final randomMotivation = motivations[Random().nextInt(motivations.length)];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: Colors.white,
          title: const Icon(Icons.sentiment_dissatisfied_rounded, color: Colors.orangeAccent, size: 80),
          content: Text(
            randomMotivation,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1A1A1A)),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _goToNextQuestion();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C74E3),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Lanjut', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            )
          ],
        );
      },
    );
  }

  void _navigateToResult() {
    final takeCount = _currentQuestions.length;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => ResultScreen(
          score: _score,
          totalQuestions: takeCount, // dinamis kalau total soal kurang dari 10
          onPlayAgain: () {
            Navigator.pop(context);
            setState(() {
              _currentIndex = 0;
              _score = 0;
              _isLoading = true;
            });
            _loadAndPrepareQuestions();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F174A),
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (_currentQuestions.isEmpty) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F174A),
        body: Center(child: Text('Data soal tidak ditemukan', style: TextStyle(color: Colors.white))),
      );
    }

    final question = _currentQuestions[_currentIndex];
    // Acak urutan pilihan jawaban untuk soal ini
    final options = List<String>.from(question.pilihanKuis)..shuffle(Random(question.id + _currentIndex));
    final takeCount = _currentQuestions.length;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F174A), Color(0xFF2C74E3)], // Dark blue to blue
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    // Header: Back Button & Progress
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.5),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            'Q${_currentIndex + 1}/$takeCount',
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    
                    // Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: (_currentIndex + 1) / takeCount,
                        backgroundColor: Colors.white.withOpacity(0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFA5F4A5)), // Light green
                        minHeight: 12,
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Title
                    Text(
                      'IngatKu',
                      style: GoogleFonts.lilitaOne(
                        fontSize: 28,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Question Card
                    Expanded(
                      flex: 5,
                      child: QuestionCard(question: question)
                          .animate(key: ValueKey(question.id))
                          .fadeIn(duration: 400.ms)
                          .slideY(begin: 0.1, end: 0),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Options
                    Expanded(
                      flex: 4,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.8,
                        ),
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          return OptionButton(
                            text: options[index],
                            onTap: () => _checkAnswer(options[index]),
                          )
                          .animate(
                            key: ValueKey('${question.id}_$index'),
                            delay: (100 * index).ms,
                          )
                          .fadeIn()
                          .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1));
                        },
                      ),
                    ),
                  ],
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }
}
