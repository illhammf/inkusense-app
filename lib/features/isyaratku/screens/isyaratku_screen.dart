import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../services/tutorial_isyarat_service.dart';

import '../providers/isyaratku_provider.dart';
import '../widgets/action_buttons_row.dart';
import '../widgets/camera_preview_box.dart';

import '../widgets/detected_letter_card.dart';
import '../widgets/isyarat_mode_toggle.dart';
import '../widgets/read_aloud_button.dart';
import '../widgets/sentence_builder_card.dart';
import '../widgets/suggestion_chips_list.dart';

class IsyaratkuScreen extends StatelessWidget {
  const IsyaratkuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => IsyaratKuProvider(),
      child: const _IsyaratkuScreenContent(),
    );
  }
}

class _IsyaratkuScreenContent extends StatelessWidget {
  const _IsyaratkuScreenContent();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<IsyaratKuProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9FAFB),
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
              onPressed: () => Navigator.pop(context),
              tooltip: 'Kembali',
            ),
          ),
        ),
        title: const Text(
          'IsyaratKu',
          style: TextStyle(
            color: Color(0xFF3B82F6),
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: IconButton(
                icon: const Icon(Icons.help_outline, color: Color(0xFF3B82F6), size: 20),
                onPressed: () {
                  _showTutorialDialog(context, provider.isSibi);
                },
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Toggle Mode (selalu tampil)
              IsyaratModeToggle(
                isSibi: provider.isSibi,
                onChanged: (val) {
                  provider.setMode(val);
                },
              ),
              const SizedBox(height: 16),

              // 2. Camera Preview (selalu tampil, selalu memproses landmark)
              Stack(
                children: [
                  CameraPreviewBox(
                    onLandmarksDetected: (landmarks) {
                      provider.processLandmarks(landmarks);
                    },
                  ),
                  Positioned(
                    top: 45,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ValueListenableBuilder<int>(
                          valueListenable: provider.inferenceTimeNotifier,
                          builder: (context, inferenceTime, child) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.speed, color: Colors.greenAccent, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$inferenceTime µs',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        ValueListenableBuilder<int>(
                          valueListenable: provider.endToEndLatencyNotifier,
                          builder: (context, latency, child) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.timer_outlined, color: Colors.orangeAccent, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    'E2E: $latency ms',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: provider.fpsNotifier,
                          builder: (context, fps, child) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.videocam, color: Colors.greenAccent, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$fps FPS',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 3. Huruf Terdeteksi
              DetectedLetterCard(
                letter: provider.detectedLetter,
                confidence: provider.confidence,
              ),
              const SizedBox(height: 16),

              // 4. Saran Kata
              SuggestionChipsList(
                suggestions: provider.suggestions,
                onSuggestionTap: (word) {
                  provider.selectSuggestion(word);
                },
              ),
              const SizedBox(height: 16),

              // 5. Kalimat (Menggabungkan kata saat ini)
              SentenceBuilderCard(
                sentence: provider.sentence,
              ),
              const SizedBox(height: 16),

              // 6. Action Buttons Row
              ActionButtonsRow(
                onBackspace: () {
                  provider.removeLetter();
                },
                onSpace: () {
                  provider.addSpace();
                },
                onClearAll: () {
                  provider.clearAll();
                },
                onSaveHistory: () async {
                  if (provider.sentence.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Kalimat masih kosong!'),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }

                  final success = await provider.saveToHistory();
                  if (context.mounted) {
                    if (success) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Kalimat berhasil disimpan ke Riwayat!'),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: Colors.green,
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Gagal menyimpan (pastikan Anda sudah login atau cek koneksi).'),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 24),

              // 7. Read Aloud Button
              ReadAloudButton(
                onTap: () {
                  provider.speakSentence();
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void _showTutorialDialog(BuildContext context, bool isSibi) async {
    final modeName = isSibi ? 'SIBI' : 'BISINDO';

    // Show Loading Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    // Fetch data
    final service = TutorialIsyaratService();
    final tutorials = await service.getTutorials(modeName);

    if (!context.mounted) return;
    Navigator.pop(context); // Close loading dialog

    String? imageUrl;
    if (tutorials.isNotEmpty && tutorials.first.imageUrl != null && tutorials.first.imageUrl!.isNotEmpty) {
      imageUrl = tutorials.first.imageUrl;
    }



    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Panduan Gerakan $modeName', 
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.6,
          child: InteractiveViewer(
            panEnabled: true,
            boundaryMargin: const EdgeInsets.all(20),
            minScale: 0.5,
            maxScale: 4.0,
            child: imageUrl != null
                ? CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                    errorWidget: (context, url, error) => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image_not_supported, size: 60, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'Gagal memuat tutorial $modeName\ndari server.', 
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.image_not_supported, size: 60, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        'Gambar tutorial $modeName\nbelum tersedia.', 
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF3B82F6))),
          ),
        ],
      ),
    );
  }
}
