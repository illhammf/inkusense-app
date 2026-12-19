import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'serial_latest_loader.dart';

/// Hasil prediksi gesture/isyarat dari model MLP.
class GestureResult {
  final String label;
  final double confidence;
  final bool isDetected;

  GestureResult({
    required this.label,
    required this.confidence,
    required this.isDetected,
  });

  @override
  String toString() =>
      'GestureResult(label: $label, confidence: ${(confidence * 100).toStringAsFixed(1)}%, isDetected: $isDetected)';
}

/// Enum untuk mode bahasa isyarat yang tersedia.
enum SignLanguageMode {
  sibi,
  bisindo,
}

/// Konfigurasi path asset untuk setiap mode bahasa isyarat.
class SignLanguageAssetConfig {
  final String modelPath;
  final String labelsPath;
  final String scalerPath;
  final int numHands; // Jumlah tangan yang dibutuhkan oleh mode ini

  const SignLanguageAssetConfig({
    required this.modelPath,
    required this.labelsPath,
    required this.scalerPath,
    required this.numHands,
  });

  /// Jumlah fitur yang diharapkan: numHands × 21 landmark × 3 koordinat (x,y,z)
  int get expectedFeatures => numHands * 63;

  /// Konfigurasi asset untuk setiap mode.
  static const Map<SignLanguageMode, SignLanguageAssetConfig?> _configs = {
    SignLanguageMode.sibi: SignLanguageAssetConfig(
      modelPath: 'assets/ml/Sibi/inkusense_SIBI.tflite',
      labelsPath: 'assets/ml/Sibi/labels_SIBI.txt',
      scalerPath: 'assets/ml/Sibi/scaler_params_SIBI.json',
      numHands: 1, // SIBI: 1 tangan → 63 fitur
    ),
    SignLanguageMode.bisindo: SignLanguageAssetConfig(
      modelPath: 'assets/ml/Bisindo/inkusense_Bisindo.tflite',
      labelsPath: 'assets/ml/Bisindo/labels_Bisindo.txt',
      scalerPath: 'assets/ml/Bisindo/scaler_params_Bisindo.json',
      numHands: 2, // BISINDO: 2 tangan → 126 fitur
    ),
  };

  /// Mendapatkan konfigurasi untuk mode tertentu.
  static SignLanguageAssetConfig? getConfig(SignLanguageMode mode) {
    return _configs[mode];
  }

  /// Memeriksa apakah mode tertentu sudah memiliki model.
  static bool isAvailable(SignLanguageMode mode) {
    return _configs[mode] != null;
  }
}

/// Service untuk melakukan inferensi gesture bahasa isyarat menggunakan TFLite.
/// Mendukung pemuatan dan pembongkaran model secara dinamis per mode.
/// Jumlah fitur input ditentukan secara dinamis oleh scaler yang di-load.
class GestureRecognitionService {
  static final GestureRecognitionService _instance =
      GestureRecognitionService._internal();
  factory GestureRecognitionService() => _instance;
  GestureRecognitionService._internal();

  // Model TFLite
  Interpreter? _interpreter;

  // Labels
  List<String> _labels = [];

  // Scaler Parameters (Min-Max)
  List<double> _dataMin = [];
  List<double> _dataMax = [];

  // Jumlah fitur yang diharapkan (dinamis berdasarkan mode)
  int _expectedFeatures = 63;
  int get expectedFeatures => _expectedFeatures;

  // Status
  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;
  String _modelError = '';

  /// Alasan pemuatan model terakhir gagal; kosong bila tidak ada.
  String get modelError => _modelError;

  // Mode yang sedang aktif
  SignLanguageMode? _currentMode;
  SignLanguageMode? get currentMode => _currentMode;

  // Threshold minimum confidence agar dianggap terdeteksi
  static const double _confidenceThreshold = 0.70;

  /// Membongkar model yang sedang aktif dan mereset semua state.
  void unloadModel() {
    _interpreter?.close();
    _interpreter = null;
    _labels = [];
    _dataMin = [];
    _dataMax = [];
    _isLoaded = false;
    _modelError = '';
    _currentMode = null;
    _expectedFeatures = 63;
    debugPrint('[ML-AUDIT] ===== MODEL UNLOADED =====');
  }

  /// Load model untuk mode tertentu.
  /// Jumlah fitur ditentukan oleh konfigurasi mode (numHands × 63).
  ///
  /// Pemuatan berjalan satu per satu (tidak pernah bersamaan) dan mode yang
  /// terakhir diminta yang menang: bila mode diganti cepat, pemuatan yang
  /// sudah digantikan dilewati atau hasilnya dibuang. Mengembalikan `true`
  /// hanya bila model [mode] benar-benar aktif.
  Future<bool> loadModelForMode(SignLanguageMode mode) async {
    final outcome =
        await _loader.run(mode, (isCurrent) => _loadModel(mode, isCurrent));
    return outcome == LoadOutcome.loaded;
  }

  final SerialLatestLoader<SignLanguageMode> _loader =
      SerialLatestLoader<SignLanguageMode>();

  Future<bool> _loadModel(
    SignLanguageMode mode,
    bool Function() isCurrent,
  ) async {
    // Jika mode yang sama sudah di-load, tidak perlu load ulang
    if (_isLoaded && _currentMode == mode) return true;

    // Unload model lama jika ada
    if (_isLoaded) {
      unloadModel();
    }

    // Cek apakah mode ini sudah memiliki model
    final config = SignLanguageAssetConfig.getConfig(mode);
    if (config == null) {
      _modelError =
          'Model ${mode.name.toUpperCase()} masih dalam pengembangan.';
      _currentMode = null;
      _isLoaded = false;
      debugPrint('[ML-AUDIT] ✗ ${mode.name.toUpperCase()}: Model belum tersedia');
      return false;
    }

    // Jumlah fitur yang diharapkan berdasarkan konfigurasi mode
    final expectedFeatures = config.expectedFeatures;
    debugPrint(
        '[ML-AUDIT] Mode: ${mode.name.toUpperCase()} | Expected features: $expectedFeatures (${config.numHands} tangan)');

    Interpreter? interpreter;
    try {
      // ===== STEP 1: Load TFLite Model =====
      debugPrint(
          '[ML-AUDIT] Step 1: Loading TFLite model for ${mode.name.toUpperCase()}...');
      debugPrint('[ML-AUDIT] Path: ${config.modelPath}');
      interpreter = await Interpreter.fromAsset(config.modelPath);
      debugPrint('[ML-AUDIT] ✓ TFLite model loaded successfully');

      // ===== STEP 2: Load Labels =====
      debugPrint('[ML-AUDIT] Step 2: Loading labels...');
      debugPrint('[ML-AUDIT] Path: ${config.labelsPath}');
      final labelsRaw = await rootBundle.loadString(config.labelsPath);
      final labels = labelsRaw
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      debugPrint('[ML-AUDIT] ✓ Labels loaded: ${labels.length} kelas → $labels');

      // ===== STEP 3: Load Scaler Parameters =====
      debugPrint('[ML-AUDIT] Step 3: Loading scaler params...');
      debugPrint('[ML-AUDIT] Path: ${config.scalerPath}');
      final scalerRaw = await rootBundle.loadString(config.scalerPath);
      final scalerJson = jsonDecode(scalerRaw) as Map<String, dynamic>;

      final dataMin = (scalerJson['data_min'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList();
      final dataMax = (scalerJson['data_max'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList();
      debugPrint(
          '[ML-AUDIT] ✓ Scaler loaded: min=${dataMin.length} values, max=${dataMax.length} values');

      // ===== STEP 4: Validasi =====
      if (dataMin.length != expectedFeatures ||
          dataMax.length != expectedFeatures) {
        throw Exception('Scaler length mismatch! Expected $expectedFeatures, '
            'got min=${dataMin.length}, max=${dataMax.length}');
      }
      debugPrint('[ML-AUDIT] ✓ Validation passed: $expectedFeatures features');

      // Pengguna sudah memilih mode lain selama memuat: hasil ini dibuang.
      if (!isCurrent()) {
        interpreter.close();
        debugPrint(
            '[ML-AUDIT] ${mode.name.toUpperCase()} dibuang: mode sudah diganti');
        return false;
      }

      _interpreter = interpreter;
      _labels = labels;
      _dataMin = dataMin;
      _dataMax = dataMax;
      _expectedFeatures = expectedFeatures;
      _isLoaded = true;
      _modelError = '';
      _currentMode = mode;
      debugPrint(
          '[ML-AUDIT] ===== ${mode.name.toUpperCase()} ML ASSETS LOADED SUCCESSFULLY =====');
      return true;
    } catch (e) {
      interpreter?.close();
      _modelError = e.toString();
      if (_modelError.startsWith('Exception: ')) {
        _modelError = _modelError.substring(11);
      }
      debugPrint('[ML-AUDIT] ✗ FAILED: $_modelError');
      _isLoaded = false;
      _currentMode = null;
      return false;
    }
  }

  /// Backward-compatible: Load model SIBI (default).
  Future<void> loadModel() async {
    await loadModelForMode(SignLanguageMode.sibi);
  }

  /// Normalisasi landmark menggunakan Min-Max Scaling.
  List<double> _normalize(List<double> landmarks) {
    final normalized = List<double>.filled(_expectedFeatures, 0.0);

    for (int i = 0; i < _expectedFeatures; i++) {
      final range = _dataMax[i] - _dataMin[i];
      if (range == 0) {
        normalized[i] = 0.0;
      } else {
        normalized[i] = (landmarks[i] - _dataMin[i]) / range;
      }
    }

    return normalized;
  }

  /// Jalankan inferensi pada landmark yang diberikan.
  /// Jumlah elemen [landmarks] harus sesuai dengan [_expectedFeatures]:
  /// - SIBI: 63 elemen (1 tangan × 21 titik × 3 koordinat)
  /// - BISINDO: 126 elemen (2 tangan × 21 titik × 3 koordinat)
  GestureResult? predict(List<double> landmarks) {
    if (!_isLoaded || _interpreter == null) {
      return GestureResult(
        label: _modelError.isNotEmpty
            ? (_modelError.length > 50
                ? _modelError.substring(0, 50)
                : _modelError)
            : 'Model Error',
        confidence: 0.0,
        isDetected: false,
      );
    }

    // Validasi panjang input (dinamis berdasarkan mode)
    if (landmarks.length != _expectedFeatures) {
      return GestureResult(
        label: 'Len ${landmarks.length}!=$_expectedFeatures',
        confidence: 0.0,
        isDetected: false,
      );
    }

    try {
      // 1. Normalisasi menggunakan Min-Max Scaling
      final normalizedLandmarks = _normalize(landmarks);

      // --- LOGGING AUDIT SEMENTARA ---
      if (_currentMode == SignLanguageMode.bisindo) {
        debugPrint('\n[AUDIT-RAW] Length: ${landmarks.length}');
        debugPrint(
            '[AUDIT-RAW] Sample Left Wrist: x=${landmarks[0].toStringAsFixed(3)}, y=${landmarks[1].toStringAsFixed(3)}');
        debugPrint(
            '[AUDIT-RAW] Sample Right Wrist: x=${landmarks[63].toStringAsFixed(3)}, y=${landmarks[64].toStringAsFixed(3)}');

        debugPrint(
            '[AUDIT-NORM] Sample Left Wrist: x=${normalizedLandmarks[0].toStringAsFixed(3)}, y=${normalizedLandmarks[1].toStringAsFixed(3)}');
        debugPrint(
            '[AUDIT-NORM] Sample Right Wrist: x=${normalizedLandmarks[63].toStringAsFixed(3)}, y=${normalizedLandmarks[64].toStringAsFixed(3)}');
      }
      // -------------------------------

      // 1. Siapkan input buffer (1, _expectedFeatures) Float32
      var input = [normalizedLandmarks];

      // 2. Siapkan output buffer (1, jumlah label) Float32
      final output =
          List<double>.filled(_labels.length, 0.0).reshape([1, _labels.length]);

      // 3. Jalankan inferensi
      _interpreter!.run(input, output);

      // 4. Ambil array probabilitas dari output
      final List<double> probabilities = (output[0] as List).cast<double>();

      // 5. Cari index dengan probabilitas tertinggi
      double bestConfidence = 0.0;
      int bestIndex = -1;

      for (int i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > bestConfidence) {
          bestConfidence = probabilities[i];
          bestIndex = i;
        }
      }

      // --- LOGGING AUDIT SEMENTARA (TOP 3) ---
      if (_currentMode == SignLanguageMode.bisindo) {
        List<MapEntry<int, double>> sortedProbs = [];
        for (int i = 0; i < probabilities.length; i++) {
          sortedProbs.add(MapEntry(i, probabilities[i]));
        }
        sortedProbs.sort((a, b) => b.value.compareTo(a.value)); // descending

        debugPrint(
            '[AUDIT-PROB] Top 1: ${_labels[sortedProbs[0].key]} (${(sortedProbs[0].value * 100).toStringAsFixed(1)}%)');
        debugPrint(
            '[AUDIT-PROB] Top 2: ${_labels[sortedProbs[1].key]} (${(sortedProbs[1].value * 100).toStringAsFixed(1)}%)');
        debugPrint(
            '[AUDIT-PROB] Top 3: ${_labels[sortedProbs[2].key]} (${(sortedProbs[2].value * 100).toStringAsFixed(1)}%)');
      }
      // ---------------------------------------

      // 6. Tentukan apakah confidence memenuhi threshold (0.70)
      final isDetected = bestConfidence >= _confidenceThreshold;

      return GestureResult(
        label: isDetected ? _labels[bestIndex] : 'Tidak Terdeteksi',
        confidence: bestConfidence,
        isDetected: isDetected,
      );
    } catch (e) {
      String errStr = e.toString();
      if (errStr.startsWith('Exception: ')) errStr = errStr.substring(11);
      return GestureResult(
        label: 'Err: $errStr',
        confidence: 0.0,
        isDetected: false,
      );
    }
  }

  /// Jalankan inferensi dan kembalikan hasil MENTAH tanpa filter threshold.
  /// Digunakan khusus untuk mode BISINDO, karena post-processor BISINDO
  /// memiliki mekanisme filtering sendiri (threshold 0.90, majority voting, dll).
  ///
  /// Perbedaan dengan [predict]:
  /// - [predict] menerapkan threshold 0.70 → label menjadi "Tidak Terdeteksi" jika di bawah.
  /// - [predictRaw] selalu mengembalikan label terbaik beserta confidence aslinya.
  GestureResult? predictRaw(List<double> landmarks) {
    if (!_isLoaded || _interpreter == null) {
      return GestureResult(
        label: _modelError.isNotEmpty
            ? (_modelError.length > 50
                ? _modelError.substring(0, 50)
                : _modelError)
            : 'Model Error',
        confidence: 0.0,
        isDetected: false,
      );
    }

    // Validasi panjang input (dinamis berdasarkan mode)
    if (landmarks.length != _expectedFeatures) {
      return GestureResult(
        label: 'Len ${landmarks.length}!=$_expectedFeatures',
        confidence: 0.0,
        isDetected: false,
      );
    }

    try {
      final normalizedInput = _normalize(landmarks);
      final input = [normalizedInput];
      final output = List.generate(1, (_) => List.filled(_labels.length, 0.0));

      final stopwatch = Stopwatch()..start();
      _interpreter!.run(input, output);
      stopwatch.stop();

      // Log Debug Audit
      _logInference(stopwatch, landmarks, normalizedInput, output[0]);

      final probabilities = output[0];
      int bestIndex = 0;
      double bestConfidence = probabilities[0].toDouble();

      for (int i = 1; i < probabilities.length; i++) {
        if (probabilities[i] > bestConfidence) {
          bestConfidence = probabilities[i].toDouble();
          bestIndex = i;
        }
      }

      // Selalu kembalikan label terbaik — post-processor yang akan memfilter
      return GestureResult(
        label: _labels[bestIndex],
        confidence: bestConfidence,
        isDetected:
            true, // Selalu true, threshold ditangani oleh BisindoPostProcessor
      );
    } catch (e) {
      String errStr = e.toString();
      if (errStr.startsWith('Exception: ')) errStr = errStr.substring(11);
      return GestureResult(
        label: 'Err: $errStr',
        confidence: 0.0,
        isDetected: false,
      );
    }
  }

  /// Membersihkan resource interpreter saat tidak digunakan lagi.
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isLoaded = false;
  }

  /// Log Debug untuk Audit Inferensi
  void _logInference(Stopwatch stopwatch, List<double> rawInput,
      List<double> normalizedInput, List<double> probabilities) {
    if (_currentMode == null) return;

    // Kumpulkan semua prediksi
    List<MapEntry<String, double>> preds = [];
    for (int i = 0; i < probabilities.length; i++) {
      preds.add(MapEntry(_labels[i], probabilities[i]));
    }

    // Urutkan berdasarkan probabilitas tertinggi
    preds.sort((a, b) => b.value.compareTo(a.value));

    final bestLabel = preds.first.key;

    String top5Str = "";
    for (int i = 0; i < 5 && i < preds.length; i++) {
      top5Str += "${preds[i].key} : ${preds[i].value.toStringAsFixed(2)}\n";
    }

    debugPrint('''
====================================================
[DEBUG INFERENSI]
====================================================
Mode: ${_currentMode!.name.toUpperCase()}
Fitur: ${rawInput.length}

Top Predictions:
$top5Str
Selected:
$bestLabel
====================================================''');
  }
}
