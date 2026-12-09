import 'package:flutter/material.dart';
import 'package:alarm/alarm.dart';
import '../features/isyaratku/services/tts_service.dart';

class AlarmRingScreen extends StatefulWidget {
  final Map<String, dynamic> schedule;
  
  const AlarmRingScreen({super.key, required this.schedule});

  @override
  State<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends State<AlarmRingScreen> {

  @override
  void initState() {
    super.initState();
    // Tambahkan Suara Robot Pintar (TTS) untuk membacakan jadwal jika bukan custom record
    // Jika custom record, maka alarm package sudah otomatis memainkan audionya sebagai ringtone.
    final bool isCustomVoice = widget.schedule['ringtoneType'] == 'custom_voice';
    if (!isCustomVoice) {
      Future.delayed(const Duration(seconds: 1), () {
        TextToSpeechService().speak("Waktunya untuk ${widget.schedule['title']}!");
      });
    }
  }

  void _stopAlarm() {
    final sid = widget.schedule['id'] as String;
    final intId = int.tryParse(sid.substring(sid.length > 8 ? sid.length - 8 : 0));
    if (intId != null) {
      Alarm.stop(intId);
    }
    TextToSpeechService().stop(); // Hentikan suara robot
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final schedule = widget.schedule;
    return Scaffold(
      backgroundColor: const Color(0xFFFF9EAA), // Pink Ceria
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Ikon Lucu
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.8, end: 1.2),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeInOutBack,
                builder: (context, val, child) {
                  return Transform.scale(
                    scale: val,
                    child: child,
                  );
                },
                child: const Icon(Icons.alarm_on_rounded, size: 140, color: Colors.white),
              ),
              const SizedBox(height: 32),
              const Text(
                "Hore! Waktunya:",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  schedule['title'],
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4C4DDC),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.music_note, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      schedule['ringtoneType'] == 'custom_voice' 
                          ? "Instruksi Suara" 
                          : "Nada: ${schedule['ringtone'] ?? 'Default'}",
                      style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 60),
              ElevatedButton(
                onPressed: _stopAlarm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF4C4DDC),
                  padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  elevation: 8,
                ),
                child: const Text("Oke, Siap!", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ),
    );
  }
}
