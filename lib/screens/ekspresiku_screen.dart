import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../services/riwayat_service.dart';
import '../widgets/riwayat_save_feedback.dart';

class EkspresikuScreen extends StatefulWidget {
  const EkspresikuScreen({super.key});

  @override
  State<EkspresikuScreen> createState() => _EkspresikuScreenState();
}

class _EkspresikuScreenState extends State<EkspresikuScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final FlutterTts flutterTts = FlutterTts();

  bool _isGenerated = false;
  bool _isPlaying = false;
  String _currentText = '';
  bool _isSaving = false;

  // Animasi untuk waveform palsu saat playing
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _initTts();

    // Setup animasi untuk waveform
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
  }

  Future<void> _setIndonesianVoice() async {
    try {
      var isIdAvailable = await flutterTts.isLanguageAvailable("id-ID");
      var isIdShortAvailable = await flutterTts.isLanguageAvailable("id");

      if (isIdAvailable) {
        await flutterTts.setLanguage("id-ID");
      } else if (isIdShortAvailable) {
        await flutterTts.setLanguage("id");
      }

      List<dynamic> voices = await flutterTts.getVoices;
      for (var voice in voices) {
        final locale = voice["locale"]?.toString() ?? "";
        final name = voice["name"]?.toString() ?? "";
        if (locale.startsWith("id") ||
            name.toLowerCase().contains("indonesia") ||
            locale.startsWith("id_ID")) {
          await flutterTts.setVoice({"name": name, "locale": locale});
          debugPrint("Voice dipastikan ke: $name ($locale)");
          break;
        }
      }
    } catch (e) {
      debugPrint("Gagal set voice spesifik: $e");
    }
  }

  Future<void> _initTts() async {
    // Delay kecil sangat membantu di Web karena browser butuh waktu me-load daftar suara
    await Future.delayed(const Duration(milliseconds: 500));

    await _setIndonesianVoice();

    // Mengatur kecepatan TTS agar bicara normal (0.5 = normal di Android)
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setPitch(1.0);

    flutterTts.setStartHandler(() {
      if (mounted) {
        setState(() {
          _isPlaying = true;
          _animController.repeat(reverse: true);
        });
      }
    });

    flutterTts.setCompletionHandler(() {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _animController.stop();
          _animController.reset();
        });
      }
    });

    flutterTts.setCancelHandler(() {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _animController.stop();
          _animController.reset();
        });
      }
    });

    flutterTts.setPauseHandler(() {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _animController.stop();
        });
      }
    });

    flutterTts.setErrorHandler((msg) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _animController.stop();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan TTS: $msg')),
        );
      }
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _animController.dispose();
    flutterTts.stop();
    super.dispose();
  }

  void _onGenerateSpeech() {
    String text = _textController.text;

    // Preprocessing (trim dan hapus spasi ganda)
    text = text.trim().replaceAll(RegExp(r'\s+'), ' ');

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teks tidak boleh kosong')),
      );
      return;
    }

    if (text.length > 250) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teks maksimal 250 karakter')),
      );
      return;
    }

    setState(() {
      _currentText = text;
      _isGenerated = true;
    });

    // Otomatis play saat generate
    _play();
  }

  Future<void> _play() async {
    // Mencegah antrean suara menumpuk dan bug stuck di browser Web
    await flutterTts.stop();
    await Future.delayed(const Duration(milliseconds: 50));

    // Panggil ulang set voice sebelum play, karena di web daftar suara seringkali lambat dimuat
    await _setIndonesianVoice();

    // Update state langsung agar UI terasa lebih responsif
    if (mounted) {
      setState(() {
        _isPlaying = true;
        _animController.repeat(reverse: true);
      });
    }

    var result = await flutterTts.speak(_currentText);

    // Jika gagal memulai pada web, reset state kembali
    if (result == 0 && mounted) {
      setState(() {
        _isPlaying = false;
        _animController.stop();
        _animController.reset();
      });
    }
  }

  Future<void> _stop() async {
    await flutterTts.stop();
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _animController.stop();
        _animController.reset();
      });
    }
  }

  Future<void> _onSimpan() async {
    if (_isSaving || _currentText.isEmpty) return;
    setState(() => _isSaving = true);
    final result = await RiwayatService().saveEvent(
      kind: RiwayatKind.ekspresiKu,
      text: _currentText,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    showRiwayatSaveResult(context, result);
  }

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
              Expanded(
                child: _isGenerated ? _buildPlayerUI() : _buildInputUI(),
              ),
              const SizedBox(height: 16),
              _isGenerated ? _buildActionButtons() : _buildGenerateButton(),
            ],
          ),
        ),
      ),
    );
  }

  // APP BAR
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
              if (_isGenerated) {
                // Jika di mode player, kembali ke input mode
                _stop();
                setState(() {
                  _isGenerated = false;
                });
              } else {
                // Kembali ke halaman sebelumnya (Home)
                Navigator.pop(context);
              }
            },
          ),
        ),
      ),
      title: const Text(
        'EkspresiKu',
        style: TextStyle(
          color: Color(0xFF2C74E3),
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
      ),
    );
  }

  // UI INPUT TEKS
  Widget _buildInputUI() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2C74E3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: TextField(
        controller: _textController,
        maxLines: null, // expand seiring mengetik
        maxLength: 250,
        style: const TextStyle(color: Colors.white, fontSize: 18),
        cursorColor: Colors.white,
        decoration: const InputDecoration(
          hintText: 'Tulis Teks Anda',
          hintStyle: TextStyle(color: Colors.black87, fontSize: 18),
          border: InputBorder.none,
          counterStyle: TextStyle(color: Colors.white70),
        ),
      ),
    );
  }

  // BUTTON GENERATE (Mode Input)
  Widget _buildGenerateButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _onGenerateSpeech,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: const Text(
          'Ubah Teks ke Suara',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // UI PLAYER MODE
  Widget _buildPlayerUI() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF2C74E3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          // Waveform area
          Container(
            margin: const EdgeInsets.all(12),
            height: 250,
            decoration: BoxDecoration(
              color: const Color(0xFF333333),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: _buildWaveform(),
            ),
          ),

          const SizedBox(height: 12),

          // Dummy Progress Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value:
                        _isPlaying ? null : 0.0, // Indeterminate ketika playing
                    backgroundColor: Colors.black26,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Color(0xFFA594F9)),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_isPlaying ? 'Mulai...' : '0:00',
                        style: const TextStyle(color: Colors.white)),
                    const Text('--:--',
                        style: TextStyle(
                            color: Colors
                                .white)), // Durasi asli tidak diketahui dari TTS
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Play / Pause Button
          GestureDetector(
            onTap: () {
              if (_isPlaying) {
                _stop();
              } else {
                _play();
              }
            },
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF6B92ED),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                _isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 40,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // BUTTON SIMPAN, AMBIL ULANG, DAN KE HOME
  Widget _buildActionButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: () {
                    _stop();
                    setState(() {
                      _isGenerated = false;
                      _textController.clear();
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE5E5E5),
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Ambil Ulang',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: () {
                    _stop();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA594F9),
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Ke Home',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _onSimpan,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF333333),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(_isSaving ? 'Menyimpan…' : 'Simpan ke Histori',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  // Waveform Animasi Sederhana
  Widget _buildWaveform() {
    // Array tinggi bar statis yang akan bereaksi terhadap animasi jika _isPlaying
    final List<double> heights = [30, 50, 40, 70, 50, 90, 60, 80, 40, 60, 30];

    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: heights.map((h) {
            // Ketika play, tinggi bar bervariasi dengan animasi sinyal
            double currentHeight = h;
            if (_isPlaying) {
              currentHeight = h *
                  (0.5 +
                      0.5 *
                          _animController.value *
                          (heights.indexOf(h) % 2 == 0 ? 1 : 0.5));
            }
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: currentHeight,
              decoration: BoxDecoration(
                color: const Color(0xFFA594F9),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
