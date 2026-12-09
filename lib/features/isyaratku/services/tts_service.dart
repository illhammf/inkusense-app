import 'package:flutter_tts/flutter_tts.dart';

class TextToSpeechService {
  // Menggunakan Singleton pattern agar instance TTS sama di seluruh aplikasi
  static final TextToSpeechService _instance = TextToSpeechService._internal();
  factory TextToSpeechService() => _instance;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;

  TextToSpeechService._internal() {
    _initTts();
  }

  /// Inisialisasi awal TTS
  Future<void> _initTts() async {
    if (_isInitialized) return;
    
    // Mengatur default ke Bahasa Indonesia
    await setLanguage("id-ID");
    
    // Mengatur default kecepatan baca (0.5 = kecepatan normal di Android)
    await setRate(0.5);
    
    // Mengatur volume maksimal
    await _flutterTts.setVolume(1.0);
    
    // Mengatur nada (pitch) normal
    await _flutterTts.setPitch(1.0);
    
    _isInitialized = true;
  }

  /// Mengubah bahasa yang digunakan
  Future<void> setLanguage(String languageCode) async {
    await _flutterTts.setLanguage(languageCode);
  }

  /// Mengubah kecepatan berbicara (0.0 hingga 1.0)
  Future<void> setRate(double rate) async {
    await _flutterTts.setSpeechRate(rate);
  }

  /// Membacakan teks
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    
    // Memastikan bahasa kembali diatur ke bahasa Indonesia sebelum membaca
    // karena di web browser seringkali reset ke default (Inggris)
    await _flutterTts.setLanguage("id-ID");
    
    // Pastikan kecepatan normal (0.5 = normal di Android)
    await _flutterTts.setSpeechRate(0.5);
    
    // Pastikan TTS berhenti terlebih dahulu sebelum mulai membaca kalimat baru
    await stop();
    await _flutterTts.speak(text);
  }

  /// Menghentikan pembacaan teks
  Future<void> stop() async {
    await _flutterTts.stop();
  }
}
