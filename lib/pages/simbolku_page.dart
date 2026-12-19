import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../constants/app_colors.dart';
import '../models/simbol_model.dart';
import '../widgets/simbol_card.dart';
import '../widgets/category_chip.dart';
import '../services/riwayat_service.dart';
import '../widgets/riwayat_save_feedback.dart';
import '../services/simbolku_service.dart';

class SimbolkuPage extends StatefulWidget {
  const SimbolkuPage({super.key});

  @override
  State<SimbolkuPage> createState() => _SimbolkuPageState();
}

class _SimbolkuPageState extends State<SimbolkuPage> {
  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  
  final List<SimbolModel> _selectedSimbols = [];
  final FlutterTts flutterTts = FlutterTts();
  
  // Database Service & State
  final _service = SimbolkuService();
  List<SimbolModel> _allSimbols = [];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadSimbols();
  }

  Future<void> _loadSimbols() async {
    setState(() => _isLoading = true);
    final data = await _service.getSimbols();
    if (mounted) {
      setState(() {
        _allSimbols = data;
        _isLoading = false;
      });
    }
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
        if (locale.startsWith("id") || name.toLowerCase().contains("indonesia") || locale.startsWith("id_ID")) {
          await flutterTts.setVoice({"name": name, "locale": locale});
          break;
        }
      }
    } catch (e) {
      debugPrint("Gagal set voice spesifik: $e");
    }
  }

  Future<void> _initTts() async {
    await Future.delayed(const Duration(milliseconds: 500));
    await _setIndonesianVoice();
    
    // Mengatur kecepatan TTS agar bicara normal (0.5 = normal di Android)
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setPitch(1.0);
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  // Derived state untuk Grid (Pencarian & Kategori)
  List<SimbolModel> get _filteredSimbols {
    return _allSimbols.where((simbol) {
      final matchesSearch = simbol.title.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCategory = _selectedCategory == 'Semua' || simbol.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();
  }

  // --- ACTIONS ---
  
  void _onSimbolTapped(SimbolModel simbol) {
    setState(() {
      _selectedSimbols.add(simbol);
    });
  }

  void _removeLastSimbol() {
    if (_selectedSimbols.isNotEmpty) {
      setState(() {
        _selectedSimbols.removeLast();
      });
    }
  }

  void _resetSimbols() {
    setState(() {
      _selectedSimbols.clear();
    });
  }

  void _speakSentence() async {
    if (_selectedSimbols.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih simbol terlebih dahulu untuk berbicara')),
      );
      return;
    }
    
    final sentence = _selectedSimbols.map((s) => s.title).join(' ');
    
    await flutterTts.stop();
    await Future.delayed(const Duration(milliseconds: 50));
    await _setIndonesianVoice();
    
    await flutterTts.speak(sentence);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Membaca: "$sentence"'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _simpanKeHistori() async {
    if (_selectedSimbols.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih simbol terlebih dahulu untuk disimpan')),
      );
      return;
    }
    if (_isSaving) return;
    final sentence = _selectedSimbols.map((s) => s.title).join(' ');
    setState(() => _isSaving = true);
    final result = await RiwayatService().saveEvent(
      kind: RiwayatKind.simbolKu,
      text: sentence,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    showRiwayatSaveResult(context, result);
  }

  // --- UI BUILDERS ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchBar(),
            _buildCategoryList(),
            const SizedBox(height: 16),
            Expanded(
              child: _buildSimbolGrid(),
            ),
            _buildPreviewSection(),
          ],
        ),
      ),
    );
  }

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
            color: AppColors.darkButton,
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            onPressed: () => Navigator.pop(context),
            tooltip: 'Kembali',
          ),
        ),
      ),
      title: const Text(
        'SimbolKu',
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.bold,
          fontSize: 24,
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: TextField(
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: 'Cari simbol...',
          hintStyle: const TextStyle(color: AppColors.textSecondary),
          prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }

  Widget _buildCategoryList() {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        scrollDirection: Axis.horizontal,
        itemCount: simbolCategories.length,
        itemBuilder: (context, index) {
          final category = simbolCategories[index];
          return CategoryChip(
            label: category,
            isSelected: _selectedCategory == category,
            onTap: () {
              setState(() {
                _selectedCategory = category;
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildSimbolGrid() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final simbols = _filteredSimbols;
    
    if (simbols.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: AppColors.textSecondary),
            SizedBox(height: 16),
            Text(
              'Simbol tidak ditemukan',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1, // Agar card berbentuk kotak
      ),
      itemCount: simbols.length,
      itemBuilder: (context, index) {
        return SimbolCard(
          simbol: simbols[index],
          onTap: () => _onSimbolTapped(simbols[index]),
        );
      },
    );
  }

  Widget _buildPreviewSection() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Kalimat Saya:',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          
          // Area Preview Kalimat
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: _selectedSimbols.isEmpty
                ? const Center(
                    child: Text(
                      'Pilih simbol untuk menyusun kalimat',
                      style: TextStyle(color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _selectedSimbols.map((simbol) {
                      return Chip(
                        avatar: Icon(simbol.icon, size: 18, color: AppColors.primary),
                        label: Text(
                          simbol.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        backgroundColor: AppColors.primary.withOpacity(0.1),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 20),
          
          // Tombol Aksi
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildActionButton(
                icon: Icons.backspace_rounded,
                label: 'Hapus',
                color: AppColors.danger,
                onTap: _removeLastSimbol,
              ),
              const SizedBox(width: 8),
              _buildActionButton(
                icon: Icons.delete_sweep_rounded,
                label: 'Ambil Ulang',
                color: AppColors.warning,
                onTap: _resetSimbols,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _speakSentence,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.volume_up_rounded, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'Bicara',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Tombol Simpan ke Histori dan Ke Home
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _simpanKeHistori,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF333333),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                  ),
                  child: const Text('Simpan ke Histori', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA594F9),
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                  ),
                  child: const Text('Ke Home', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
