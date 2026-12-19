import 'dart:async';
import 'package:flutter/material.dart';
import '../../../services/riwayat_service.dart';
import '../services/dictionary_service.dart';
import '../services/gesture_recognition_service.dart';
import '../services/landmark_service.dart';
import '../services/tts_service.dart';

class IsyaratKuProvider extends ChangeNotifier {
  final DictionaryService _dictionaryService = DictionaryService();
  final GestureRecognitionService _gestureService = GestureRecognitionService();
  final LandmarkService _landmarkService = LandmarkService();
  final TextToSpeechService _ttsService = TextToSpeechService();

  bool _isSibi = true; // true = SIBI, false = BISINDO
  String _detectedLetter = '-';
  double _confidence = 0.0;
  List<String> _suggestions = [];
  String _sentence = '';
  bool _isSaving = false;
  
  Timer? _clearTimer;
  
  // Notifier untuk inference time agar tidak membebani rebuild seluruh layar
  final ValueNotifier<int> inferenceTimeNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> endToEndLatencyNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> fpsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> cameraFpsNotifier = ValueNotifier<int>(0);
  
  DateTime _lastFpsTime = DateTime.now();
  int _frameCount = 0;
  
  DateTime _lastCameraFpsTime = DateTime.now();
  int _cameraFrameCount = 0;

  void _resetClearTimer() {
    _clearTimer?.cancel();
    _clearTimer = Timer(const Duration(seconds: 5), () {
      _detectedLetter = '-';
      _confidence = 0.0;
      _stableLetter = '';
      _stableCount = 0;
      inferenceTimeNotifier.value = 0;
      endToEndLatencyNotifier.value = 0;
      fpsNotifier.value = 0;
      cameraFpsNotifier.value = 0;
      notifyListeners();
    });
  }

  // Getters
  bool get isSibi => _isSibi;
  String get detectedLetter => _detectedLetter;
  double get confidence => _confidence;
  List<String> get suggestions => _suggestions;
  String get sentence => _sentence;
  bool get isSaving => _isSaving;
  bool get isModelLoaded => _gestureService.isLoaded;

  /// Apakah mode saat ini memiliki model ML yang tersedia.
  bool get isCurrentModeAvailable => SignLanguageAssetConfig.isAvailable(
    _isSibi ? SignLanguageMode.sibi : SignLanguageMode.bisindo,
  );

  /// Mode bahasa isyarat yang sedang aktif.
  SignLanguageMode get currentSignLanguageMode =>
      _isSibi ? SignLanguageMode.sibi : SignLanguageMode.bisindo;

  IsyaratKuProvider() {
    _init();
  }

  Future<void> _init() async {
    await _dictionaryService.loadDictionary();
    await _configureForCurrentMode();
    _updateSuggestions();
    notifyListeners();
  }

  /// Mengkonfigurasi seluruh pipeline sesuai mode yang sedang aktif.
  Future<void> _configureForCurrentMode() async {
    final mode = currentSignLanguageMode;
    _landmarkService.configureForMode(mode);
    await _gestureService.loadModelForMode(mode);
  }

  // Mode Toggle
  void setMode(bool isSibiMode) {
    if (_isSibi == isSibiMode) return;

    _isSibi = isSibiMode;
    _resetDetectionState();
    _configureForCurrentMode();
    notifyListeners();
  }

  /// Mereset seluruh state deteksi saat berpindah mode.
  void _resetDetectionState() {
    _detectedLetter = '-';
    _confidence = 0.0;
    _sentence = '';

    // Reset state SIBI stabilisasi
    _stableLetter = '';
    _stableCount = 0;
    _cooldown = false;

    _suggestions = [];
  }

  // ==========================================
  // SIBI STABILISASI (TIDAK DIUBAH)
  // ==========================================
  String _stableLetter = '';
  int _stableCount = 0;
  static const int _stableThreshold = 10; // 10 frame berturut-turut
  bool _cooldown = false;

  // ==========================================
  // LANDMARK PROCESSING (ROUTING PER MODE)
  // ==========================================

  void onPredictionReceived(String letter, {double confidenceValue = 0.0}) {
    if (_detectedLetter != letter || _confidence != confidenceValue) {
      _detectedLetter = letter;
      _confidence = confidenceValue;
      notifyListeners();
    }
  }

  /// Entry point pemrosesan landmark dari kamera.
  /// Routing otomatis berdasarkan mode:
  /// - SIBI → predict() + stabilisasi sederhana (logika lama, TIDAK DIUBAH)
  /// - BISINDO → predictRaw() + BisindoPostProcessor
  void processLandmarks(List<double> landmarks) {
    if (!isCurrentModeAvailable || !_gestureService.isLoaded) {
      return;
    }

    _frameCount++;
    final now = DateTime.now();
    final int diffMs = now.difference(_lastFpsTime).inMilliseconds;
    if (diffMs >= 500) {
      fpsNotifier.value = (_frameCount * 1000 / diffMs).round();
      _frameCount = 0;
      _lastFpsTime = now;
    }

    final stopwatch = Stopwatch()..start();
    _resetClearTimer(); // Reset timer setiap kali ada tangan yang terdeteksi

    if (_isSibi) {
      _processLandmarksSibi(landmarks);
    } else {
      _processLandmarksBisindo(landmarks);
    }
    
    stopwatch.stop();
    inferenceTimeNotifier.value = stopwatch.elapsedMicroseconds;
  }

  /// Menyimpan latency total (dari tangkap frame -> MediaPipe -> TFLite)
  void updateEndToEndLatency(int ms) {
    endToEndLatencyNotifier.value = ms;
  }

  /// Dipanggil setiap kali kamera menghasilkan frame (meskipun tidak diproses AI)
  void incrementCameraFrame() {
    _cameraFrameCount++;
    final now = DateTime.now();
    final int diffMs = now.difference(_lastCameraFpsTime).inMilliseconds;
    if (diffMs >= 500) {
      cameraFpsNotifier.value = (_cameraFrameCount * 1000 / diffMs).round();
      _cameraFrameCount = 0;
      _lastCameraFpsTime = now;
    }
  }

  /// Pemrosesan SIBI — LOGIKA LAMA, TIDAK DIUBAH SAMA SEKALI.
  void _processLandmarksSibi(List<double> landmarks) {
    final result = _gestureService.predict(landmarks);

    if (result != null) {
      onPredictionReceived(
        result.label,
        confidenceValue: result.confidence,
      );

      if (result.isDetected && result.label.length == 1) {
        _processStableLetterSibi(result.label);
      } else {
        _stableLetter = '';
        _stableCount = 0;
      }
    } else {
      onPredictionReceived('Tidak Terdeteksi', confidenceValue: 0.0);
      _stableLetter = '';
      _stableCount = 0;
    }
  }

  /// Stabilisasi SIBI — LOGIKA LAMA, TIDAK DIUBAH SAMA SEKALI.
  void _processStableLetterSibi(String letter) {
    if (letter == _stableLetter) {
      _stableCount++;
    } else {
      _stableLetter = letter;
      _stableCount = 1;
      _cooldown = false;
    }

    if (_stableCount >= _stableThreshold && !_cooldown) {
      addLetter(letter);
      _cooldown = true;
      
      // Secara otomatis mengucapkan huruf yang baru saja stabil
      _ttsService.speak(letter.toLowerCase());
    }
  }

  /// Pemrosesan BISINDO — SEMENTARA menggunakan jalur yang sama dengan SIBI
  /// untuk keperluan audit pipeline. BisindoPostProcessor dinonaktifkan.
  /// TODO: Aktifkan kembali BisindoPostProcessor setelah pipeline dipastikan benar.
  void _processLandmarksBisindo(List<double> landmarks) {
    // Sementara menggunakan predict() (threshold 0.70) seperti SIBI
    // agar bisa melihat hasil inferensi murni tanpa filter tambahan
    final result = _gestureService.predict(landmarks);

    if (result != null) {
      onPredictionReceived(
        result.label,
        confidenceValue: result.confidence,
      );

      if (result.isDetected && result.label.length == 1) {
        // Gunakan stabilisasi sederhana yang sama dengan SIBI
        _processStableLetterSibi(result.label);
      } else {
        _stableLetter = '';
        _stableCount = 0;
      }
    } else {
      onPredictionReceived('Tidak Terdeteksi', confidenceValue: 0.0);
      _stableLetter = '';
      _stableCount = 0;
    }
  }

  // ==========================================
  // AKSI KALIMAT (SHARED, TIDAK DIUBAH)
  // ==========================================

  void addLetter([String? letter]) {
    final charToAdd = letter ?? _detectedLetter;
    if (charToAdd != '-' && charToAdd != 'Tidak Terdeteksi' && !charToAdd.startsWith('Err:')) {
      _sentence += charToAdd;
      _updateSuggestions();
      notifyListeners();
    }
  }

  void removeLetter() {
    if (_sentence.isNotEmpty) {
      _sentence = _sentence.substring(0, _sentence.length - 1);
      _updateSuggestions();
      notifyListeners();
    }
  }

  void addSpace() {
    if (_sentence.isNotEmpty && !_sentence.endsWith(' ')) {
      _sentence += ' ';
      _updateSuggestions();
      notifyListeners();
    }
  }

  void clearAll() {
    _sentence = '';
    _updateSuggestions();
    notifyListeners();
  }

  void clearSentence() {
    clearAll();
  }

  void selectSuggestion(String word) {
    final words = _sentence.split(' ');
    if (words.isNotEmpty) {
      words.removeLast();
      words.add(word);
      _sentence = words.join(' ');
    } else {
      _sentence = word;
    }
    _sentence += ' ';
    _updateSuggestions();
    notifyListeners();
  }

  void _updateSuggestions() {
    final words = _sentence.split(' ');
    final lastWord = words.isNotEmpty ? words.last : '';
    if (lastWord.isEmpty) {
      _suggestions = [];
    } else {
      _suggestions = _dictionaryService.getSuggestions(lastWord);
    }
  }

  // Text To Speech
  Future<void> speakSentence() async {
    if (_sentence.trim().isNotEmpty) {
      await _ttsService.speak(_sentence.toLowerCase());
    }
  }

  Future<void> stopSpeaking() async {
    await _ttsService.stop();
  }

  /// Nilai kolom `sign_mode` untuk mode yang dipilih.
  static String signModeFor({required bool isSibi}) =>
      isSibi ? 'SIBI' : 'BISINDO';

  /// Menyimpan kalimat ke Riwayat anak aktif lewat [RiwayatService].
  /// Pemanggil menampilkan pesan dari [SaveResult]; tidak ada pesan sukses
  /// kecuali data benar-benar tersimpan.
  Future<SaveResult> saveToHistory() async {
    if (_isSaving) return const SaveResult(SaveStatus.failed);
    _isSaving = true;
    notifyListeners();
    try {
      return await RiwayatService().saveEvent(
        kind: RiwayatKind.isyaratKu,
        text: _sentence,
        signMode: signModeFor(isSibi: _isSibi),
      );
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    super.dispose();
  }
}
