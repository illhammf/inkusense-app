import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../services/landmark_service.dart';
import '../providers/isyaratku_provider.dart';

class CameraPreviewBox extends StatefulWidget {
  /// Callback yang dipanggil setiap kali MediaPipe berhasil mengekstrak 63 landmark.
  /// Jika null, frame tidak akan diproses (hanya preview).
  final void Function(List<double> landmarks)? onLandmarksDetected;

  const CameraPreviewBox({super.key, this.onLandmarksDetected});

  @override
  State<CameraPreviewBox> createState() => _CameraPreviewBoxState();
}

class _CameraPreviewBoxState extends State<CameraPreviewBox> {
  CameraController? _controller;
  final LandmarkService _landmarkService = LandmarkService();
  bool _isInitialized = false;
  bool _isProcessingFrame = false;
  List<double>? _latestLandmarks;
  bool _isFrontCamera = true;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      // Gunakan kamera depan jika ada, jika tidak gunakan kamera pertama
      final frontCamera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      _isFrontCamera = frontCamera.lensDirection == CameraLensDirection.front;

      await _controller!.initialize();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });

        // Mulai streaming frame ke pipeline MediaPipe → TFLite
        _startImageStream();
      }
    } catch (e) {
      debugPrint("Error initializing camera: $e");
    }
  }

  /// Memulai image stream dari kamera.
  /// Setiap frame akan dikirim ke LandmarkService (MediaPipe Hands)
  /// untuk diekstrak menjadi 63 landmark, lalu diteruskan ke callback.
  void _startImageStream() {
    debugPrint("[CameraPreview] 🎬 _startImageStream() dipanggil!");
    if (_controller == null || !_controller!.value.isInitialized) {
      debugPrint("[CameraPreview] ❌ Controller belum siap!");
      return;
    }
    debugPrint("[CameraPreview] ✅ Mulai streaming frame dari kamera...");

    _controller!.startImageStream((CameraImage image) async {
      final startTime = DateTime.now();
      
      // Hitung FPS Kamera Murni (sebelum frame dibuang)
      if (mounted) {
        context.read<IsyaratKuProvider>().incrementCameraFrame();
      }

      // Proteksi: Pastikan frame sebelumnya sudah selesai diproses
      // agar tidak terjadi multiple processing yang bertumpuk
      if (_isProcessingFrame) return;
      _isProcessingFrame = true;

      try {
        // Kirim frame ke MediaPipe Hands beserta orientasi rotasi kamera HP
        final landmarks = await _landmarkService.processImage(
          image, 
          _controller!.description.sensorOrientation,
        );

        // Update state untuk menggambar kerangka tangan
        if (mounted) {
          setState(() {
            _latestLandmarks = landmarks;
          });
        }

        // Jika landmark berhasil dideteksi (21 titik × 3 = 63 koordinat),
        // kirim hasilnya ke callback agar diproses oleh GestureRecognitionService
        if (landmarks != null && widget.onLandmarksDetected != null) {
          debugPrint("[CameraPreview] ✅ Landmark diterima! Mengirim ke Provider...");
          widget.onLandmarksDetected!(landmarks);
          
          if (mounted) {
            final endTime = DateTime.now();
            final latencyMs = endTime.difference(startTime).inMilliseconds;
            context.read<IsyaratKuProvider>().updateEndToEndLatency(latencyMs);
            
            // Print ke Terminal (Opsi 2)
            debugPrint("[LOG] Proses satu frame memakan waktu: $latencyMs ms");
          }
        }
      } catch (e) {
        debugPrint("[CameraPreview] ❌ Error processing frame: $e");
      } finally {
        // Lepaskan flag agar frame berikutnya bisa diproses
        _isProcessingFrame = false;
      }
    });
  }

  @override
  void dispose() {
    // Hentikan image stream terlebih dahulu sebelum dispose controller
    _controller?.stopImageStream().catchError((_) {});
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF3B82F6), width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: _isInitialized && _controller != null
            ? Stack(
                children: [
                  // Camera Feed dengan Aspect Ratio yang proporsional
                  SizedBox(
                    width: double.infinity,
                    child: AspectRatio(
                      aspectRatio: _controller!.value.aspectRatio,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CameraPreview(_controller!),
                          if (_latestLandmarks != null)
                            CustomPaint(
                              painter: HandLandmarkerPainter(
                                _latestLandmarks!, 
                                isFrontCamera: _isFrontCamera,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // === Overlay Badges ===

                  // Status Badge (kiri atas) — menampilkan status MediaPipe langsung di layar
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      constraints: const BoxConstraints(maxWidth: 250),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _landmarkService.statusText,
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // Frame Counter Badge (kanan atas)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _landmarkService.isMediaPipeReady ? Icons.check_circle : Icons.warning,
                            color: _landmarkService.isMediaPipeReady ? Colors.greenAccent : Colors.orangeAccent,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'F:${_landmarkService.frameCount}',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Frame Markers (Bottom Left)
                  Positioned(
                    bottom: 16,
                    left: 16,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: Color(0xFF3B82F6), width: 2),
                          bottom: BorderSide(color: Color(0xFF3B82F6), width: 2),
                        ),
                      ),
                    ),
                  ),

                  // Frame Markers (Bottom Right)
                  Positioned(
                    bottom: 16,
                    right: 16,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        border: Border(
                          right: BorderSide(color: Color(0xFF3B82F6), width: 2),
                          bottom: BorderSide(color: Color(0xFF3B82F6), width: 2),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : const SizedBox(
                height: 280,
                child: Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
      ),
    );
  }
}

/// Painter untuk menggambar kerangka tangan (seperti MediaPipe Studio)
/// Mendukung 1 tangan (63 nilai) untuk SIBI dan 2 tangan (126 nilai) untuk BISINDO.
class HandLandmarkerPainter extends CustomPainter {
  final List<double> landmarks; // 63 nilai (1 tangan) atau 126 nilai (2 tangan)
  final bool isFrontCamera;

  HandLandmarkerPainter(this.landmarks, {this.isFrontCamera = true});

  /// Sambungan kerangka MediaPipe (Connections) untuk 1 tangan
  static const List<List<int>> _connections = [
    // Ibu Jari (Thumb)
    [0, 1], [1, 2], [2, 3], [3, 4],
    // Telunjuk (Index)
    [0, 5], [5, 6], [6, 7], [7, 8],
    // Tengah (Middle)
    [5, 9], [9, 10], [10, 11], [11, 12],
    // Manis (Ring)
    [9, 13], [13, 14], [14, 15], [15, 16],
    // Kelingking (Pinky)
    [13, 17], [0, 17], [17, 18], [18, 19], [19, 20],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Tentukan jumlah tangan berdasarkan panjang data
    final int numHands;
    if (landmarks.length == 63) {
      numHands = 1;
    } else if (landmarks.length == 126) {
      numHands = 2;
    } else {
      return; // Data tidak valid, skip
    }

    // Warna untuk tangan pertama (hijau + merah)
    final paintPoint1 = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.fill;
    final paintLine1 = Paint()
      ..color = Colors.redAccent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    // Warna untuk tangan kedua (cyan + biru) — hanya untuk BISINDO
    final paintPoint2 = Paint()
      ..color = Colors.cyanAccent
      ..style = PaintingStyle.fill;
    final paintLine2 = Paint()
      ..color = Colors.blueAccent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    for (int h = 0; h < numHands; h++) {
      final int offset = h * 63; // Tangan ke-2 mulai dari index 63

      // Cek apakah tangan ini valid (bukan padding 0.0)
      // Jika semua 63 nilai = 0.0, skip menggambar tangan ini
      bool allZero = true;
      for (int i = offset; i < offset + 63; i++) {
        if (landmarks[i] != 0.0) {
          allZero = false;
          break;
        }
      }
      if (allZero) continue;

      // Pilih warna berdasarkan tangan ke berapa
      final paintPoint = h == 0 ? paintPoint1 : paintPoint2;
      final paintLine = h == 0 ? paintLine1 : paintLine2;

      // Ekstrak 21 titik (x, y) menjadi offset yang disesuaikan dengan ukuran layar
      List<Offset> points = [];
      for (int i = 0; i < 21; i++) {
        // Koordinat sudah disesuaikan agar formatnya konsisten:
        // - SIBI: ditransformasi dari portrait ke landscape (lm.y, 1-lm.x)
        // - BISINDO: diambil mentah dari sensor landscape (rotasi=0)
        // Keduanya menghasilkan ruang koordinat yang sama untuk PAINTER.
        double x = landmarks[offset + i * 3];
        double y = landmarks[offset + i * 3 + 1];

        // Jika kamera depan, mirror sumbu X
        if (isFrontCamera) {
          x = 1.0 - x;
        }

        points.add(Offset(x * size.width, y * size.height));
      }

      // Gambar Garis
      for (var conn in _connections) {
        canvas.drawLine(points[conn[0]], points[conn[1]], paintLine);
      }

      // Gambar Titik
      for (var point in points) {
        canvas.drawCircle(point, 4, paintPoint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant HandLandmarkerPainter oldDelegate) {
    return oldDelegate.landmarks != landmarks;
  }
}

