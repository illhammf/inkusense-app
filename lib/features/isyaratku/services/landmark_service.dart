import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:hand_landmarker/hand_landmarker.dart';
import 'gesture_recognition_service.dart';

class LandmarkService {
  static final LandmarkService _instance = LandmarkService._internal();
  factory LandmarkService() => _instance;

  HandLandmarkerPlugin? _handLandmarker;
  bool _isBusy = false;
  bool _isMediaPipeReady = false;
  // Status yang bisa dibaca oleh UI
  String statusText = 'Memulai...';
  int frameCount = 0;
  bool get isMediaPipeReady => _isMediaPipeReady;

  // Konfigurasi jumlah tangan berdasarkan mode aktif
  int _numHands = 1;
  int get numHands => _numHands;

  LandmarkService._internal() {
    _initWithNumHands(1); // Default: SIBI (1 tangan)
  }

  /// Inisialisasi HandLandmarkerPlugin dengan jumlah tangan tertentu.
  /// Dipanggil saat pertama kali atau saat berpindah mode.
  void _initWithNumHands(int numHands) {
    // Dispose yang lama terlebih dahulu
    _handLandmarker?.dispose();
    _handLandmarker = null;
    _isMediaPipeReady = false;

    _numHands = numHands;

    // Coba GPU terlebih dahulu
    try {
      _handLandmarker = HandLandmarkerPlugin.create(
        numHands: numHands,
        delegate: HandLandmarkerDelegate.gpu,
      );
      _isMediaPipeReady = true;
      statusText = 'MediaPipe OK (GPU) | Tangan: $numHands';
    } catch (e1) {
      // Fallback ke CPU
      try {
        _handLandmarker = HandLandmarkerPlugin.create(
          numHands: numHands,
          delegate: HandLandmarkerDelegate.cpu,
        );
        _isMediaPipeReady = true;
        statusText = 'MediaPipe OK (CPU) | Tangan: $numHands';
      } catch (e2) {
        _isMediaPipeReady = false;
        statusText = 'MediaPipe GAGAL';
      }
    }

    debugPrint('[LandmarkService] Initialized: numHands=$numHands, ready=$_isMediaPipeReady');
  }

  /// Mengkonfigurasi ulang HandLandmarker sesuai mode bahasa isyarat.
  /// - SIBI: 1 tangan → 63 fitur
  /// - BISINDO: 2 tangan → 126 fitur
  void configureForMode(SignLanguageMode mode) {
    final requiredHands = mode == SignLanguageMode.sibi ? 1 : 2;

    // Jangan re-init jika jumlah tangan tidak berubah
    if (requiredHands == _numHands && _isMediaPipeReady) {
      debugPrint('[LandmarkService] Mode ${mode.name.toUpperCase()} sudah aktif, skip re-init');
      return;
    }

    debugPrint('[LandmarkService] Reconfiguring for ${mode.name.toUpperCase()} (numHands=$requiredHands)');
    _initWithNumHands(requiredHands);
  }

  /// Mengekstrak koordinat (x, y, z) dari satu tangan menjadi 63 fitur.
  /// Fungsi ini mentransformasi (y, 1-x) khusus untuk SIBI (Backward Compatible).
  List<double> _extractHandCoords(Hand hand) {
    List<double> coords = [];
    for (var lm in hand.landmarks) {
      // Sesuaikan koordinat dari landscape (raw kamera) ke portrait layar
      coords.add(lm.y);         // X layar (horizontal)
      coords.add(1.0 - lm.x);   // Y layar (vertikal)
      coords.add(lm.z);
    }
    return coords;
  }



  Future<List<double>?> processImage(CameraImage image, int sensorOrientation) async {
    if (_isBusy) return null;
    _isBusy = true;
    frameCount++;

    try {
      // === JIKA MEDIAPIPE BERHASIL ===
      if (_isMediaPipeReady && _handLandmarker != null) {
        final List<Hand> hands = _handLandmarker!.detect(image, sensorOrientation);

        if (hands.isEmpty) {
          statusText = 'MediaPipe OK | Tidak ada tangan (frame $frameCount)';
          return null;
        }

        if (_numHands == 1) {
          // === MODE SIBI: 1 tangan → 63 fitur ===
          final hand = hands.first;
          final coords = _extractHandCoords(hand);

          if (coords.length == 63) {
            statusText = '🖐️ Tangan terdeteksi! (frame $frameCount)';
            return coords;
          }
          return null;
        } else {
          // === MODE BISINDO: 2 tangan → 126 fitur ===
          // Python model dilatih dengan urutan: [Kiri (63), Kanan (63)]
          List<double> leftHandCoords = List<double>.filled(63, 0.0);
          List<double> rightHandCoords = List<double>.filled(63, 0.0);

          if (hands.length >= 2) {
            // Ada 2 tangan, tentukan Kiri/Kanan berdasarkan label handedness
            for (var hand in hands) {
              if (hand.handedness == 'Left') {
                leftHandCoords = _extractHandCoords(hand);
              } else if (hand.handedness == 'Right') {
                rightHandCoords = _extractHandCoords(hand);
              }
            }
            
            // Fallback jika label handedness sama (misal terdeteksi 2 kiri)
            if (leftHandCoords.every((e) => e == 0.0)) {
              leftHandCoords = _extractHandCoords(hands[0]);
            }
            if (rightHandCoords.every((e) => e == 0.0)) {
              rightHandCoords = _extractHandCoords(hands[1]);
            }
            
            statusText = '🖐️🖐️ 2 tangan terdeteksi (Kiri & Kanan)! (frame $frameCount)';
          } else {
            // Hanya ada 1 tangan terdeteksi.
            final hand = hands.first;
            if (hand.handedness == 'Left') {
              leftHandCoords = _extractHandCoords(hand);
            } else {
              // Jika Right atau Unknown, masukkan ke Kanan
              rightHandCoords = _extractHandCoords(hand);
            }
            statusText = '🖐️ 1 tangan terdeteksi (${hand.handedness}) (frame $frameCount)';
          }

          // Gabungkan: [Kiri, Kanan] sesuai format dataset Python
          final combined = [...leftHandCoords, ...rightHandCoords];

          if (combined.length == 126) {
            return combined;
          }
          return null;
        }
      }

      return null;

    } catch (e) {
      statusText = 'Error: ${e.toString().length > 50 ? e.toString().substring(0, 50) : e}';
      return null;
    } finally {
      _isBusy = false;
    }
  }

  void dispose() {
    _handLandmarker?.dispose();
  }
}
