import 'dart:async';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import '../services/riwayat_service.dart';
import '../widgets/riwayat_save_feedback.dart';

class CaptionkuScreen extends StatefulWidget {
  const CaptionkuScreen({super.key});

  @override
  State<CaptionkuScreen> createState() => _CaptionkuScreenState();
}

class _CaptionkuScreenState extends State<CaptionkuScreen>
    with SingleTickerProviderStateMixin {
  // ── STT ──
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _speechAvailable = false;

  // Buffer teks
  String _partialText = '';
  String _finalText = '';
  bool _isSaving = false;

  // Timer durasi
  Timer? _timer;
  int _elapsedSeconds = 0;

  // Animasi pulse ring
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _speech.cancel();
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  // ── INIT STT ──
  Future<void> _initSpeech() async {
    try {
      _speechAvailable = await _speech.initialize(
        onStatus: _onStatus,
        onError: (error) {
          debugPrint('STT Error: ${error.errorMsg}');
          // Abaikan error jika user sedang diam atau tidak ada kecocokan
          if (error.errorMsg == 'error_no_match' || error.errorMsg == 'error_speech_timeout') {
            return;
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('STT Error: ${error.errorMsg}')),
            );
          }
          if (_isListening && mounted) {
            _stopListening();
          }
        },
      );
    } catch (e) {
      debugPrint('Gagal init STT: $e');
    }
    if (mounted) setState(() {});
  }

  void _onStatus(String status) {
    // Auto-restart jika engine berhenti sementara user masih listening
    if ((status == 'done' || status == 'notListening') &&
        _isListening &&
        mounted) {
      
      // Amankan teks parsial terakhir ke teks final sebelum sesi baru
      if (_partialText.isNotEmpty) {
        setState(() {
          _finalText += _finalText.isEmpty ? _partialText : ' $_partialText';
          _partialText = '';
        });
      }

      Future.delayed(const Duration(milliseconds: 300), () {
        if (_isListening && mounted) _listenInternal();
      });
    }
  }

  // ── START / STOP ──
  void _startListening() async {
    if (!_speechAvailable) {
      await _initSpeech();
      if (!_speechAvailable) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speech recognition tidak tersedia atau ditolak')),
        );
        return;
      }
    }
    setState(() {
      _isListening = true;
      _partialText = '';
      _finalText = '';
      _elapsedSeconds = 0;
    });
    _pulseController.repeat();
    _startTimer();
    _listenInternal();
  }

  void _listenInternal() {
    if (!_speechAvailable || !_isListening) return;
    _speech.listen(
      onResult: _onResult,
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 10), // Diperpanjang menjadi 10 detik agar tidak mudah terputus saat diam
      localeId: 'id-ID',
      cancelOnError: false,
    );
  }

  void _onResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    
    // Abaikan result yang datang telat setelah user menekan tombol Berhenti
    if (!_isListening) return;

    setState(() {
      // Selalu simpan di partialText selama sesi berjalan.
      // Kita gabungkan ke _finalText HANYA saat sesi benar-benar selesai
      // (onStatus 'done' atau saat user menekan Berhenti).
      // Ini mencegah duplikasi teks (misal: "Halo halo").
      _partialText = result.recognizedWords;
    });
  }

  void _stopListening() {
    _speech.stop();
    _pulseController.stop();
    _pulseController.reset();
    _timer?.cancel();
    setState(() {
      _isListening = false;
      if (_partialText.isNotEmpty) {
        _finalText += _finalText.isEmpty ? _partialText : ' $_partialText';
      }
      _partialText = '';
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  String get _formattedTime {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m : $s';
  }

  /// Teks lebih dari 5000 karakter tidak dipotong: hasilnya pesan
  /// [SaveStatus.tooLong] yang menyebut panjang teks.
  Future<void> _onSimpan() async {
    if (_isSaving || _finalText.isEmpty) return;
    setState(() => _isSaving = true);
    final result = await RiwayatService().saveEvent(
      kind: RiwayatKind.captionKu,
      text: _finalText,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    showRiwayatSaveResult(context, result);
  }

  // ═══════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Expanded(child: _buildMainPanel()),
              const SizedBox(height: 16),
              _buildBottomButtons(),
            ],
          ),
        ),
      ),
    );
  }

  // ── APP BAR ──
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF333333),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            onPressed: () {
              if (_isListening) _stopListening();
              Navigator.pop(context);
            },
            tooltip: 'Kembali',
          ),
        ),
      ),
      title: const Text(
        'CaptionKu',
        style: TextStyle(
          color: Color(0xFF2C74E3),
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
      ),
    );
  }

  // ── PANEL UTAMA ──
  Widget _buildMainPanel() {
    // Tentukan konten berdasarkan state
    final String displayText = _buildDisplayText();
    final bool hasText = displayText.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF2C74E3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: _isListening && !hasText
          ? _buildTimerView()       // State: listening, belum ada teks
          : hasText
              ? _buildCaptionView(displayText)  // State: ada teks caption
              : _buildIdleView(),   // State: idle, belum mulai
    );
  }

  String _buildDisplayText() {
    String text = _finalText;
    if (_partialText.isNotEmpty) {
      text += text.isEmpty ? _partialText : ' $_partialText';
    }
    return text;
  }

  // ── STATE IDLE (belum mulai) ──
  Widget _buildIdleView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF333333),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFA594F9).withValues(alpha: 0.3),
                  blurRadius: 40,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: const Icon(Icons.mic_none_rounded,
                color: Colors.white, size: 60),
          ),
          const SizedBox(height: 32),
          const Text(
            'Tekan "Mulai" untuk\nmendengarkan suara',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ── STATE LISTENING + TIMER (sesuai mockup 1) ──
  Widget _buildTimerView() {
    return Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            return CustomPaint(
              painter: _PulseRingPainter(
                progress: _pulseController.value,
                color: const Color(0xFFA594F9),
              ),
              child: Center(
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF333333),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFA594F9).withValues(alpha: 0.4),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      _formattedTime,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── STATE CAPTION TEKS (sesuai mockup 2) ──
  Widget _buildCaptionView(String displayText) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        reverse: true,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  height: 1.6,
                ),
              ),
              if (_isListening) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildPulsingDot(),
                    const SizedBox(width: 8),
                    Text(
                      'Mendengarkan... $_formattedTime',
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── TOMBOL BAWAH ──
  Widget _buildBottomButtons() {
    // Sedang mendengarkan → tombol Berhenti (merah)
    if (_isListening) {
      return _buildFullButton(
        label: 'Berhenti',
        icon: Icons.stop_rounded,
        color: const Color(0xFFE53E3E),
        onPressed: _stopListening,
      );
    }

    // Ada hasil caption → Simpan + Mulai Ulang + Ke Home
    if (_finalText.isNotEmpty) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildFullButton(
                  label: 'Ambil Ulang',
                  color: const Color(0xFFE5E5E5),
                  textColor: Colors.black87,
                  onPressed: () {
                    setState(() {
                      _finalText = '';
                      _partialText = '';
                      _elapsedSeconds = 0;
                    });
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildFullButton(
                  label: 'Ke Home',
                  color: const Color(0xFFA594F9),
                  textColor: Colors.black87,
                  onPressed: () {
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildFullButton(
            label: _isSaving ? 'Menyimpan…' : 'Simpan ke Histori',
            color: const Color(0xFF333333),
            onPressed: _isSaving ? null : _onSimpan,
          ),
        ],
      );
    }

    // Idle → tombol Mulai
    return _buildFullButton(
      label: 'Mulai',
      icon: Icons.mic,
      color: Colors.black,
      onPressed: _startListening,
    );
  }

  // ── KOMPONEN REUSABLE ──

  Widget _buildFullButton({
    required String label,
    required Color color,
    required VoidCallback? onPressed,
    IconData? icon,
    Color textColor = Colors.white,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 24),
              const SizedBox(width: 8),
            ],
            Text(label,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildPulsingDot() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.redAccent
                .withValues(alpha: 0.5 + 0.5 * _pulseController.value),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════
// CUSTOM PAINTER: Cincin pulsating ungu
// ═══════════════════════════════════════════

class _PulseRingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _PulseRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // 3 cincin konsentris yang menyebar
    for (int i = 0; i < 3; i++) {
      final ringProgress = ((progress + i * 0.33) % 1.0);
      final radius = 65.0 + (maxRadius - 65) * ringProgress;
      final opacity = (1.0 - ringProgress) * 0.5;

      final paint = Paint()
        ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_PulseRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
