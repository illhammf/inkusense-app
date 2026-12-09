import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/riwayat_service.dart';
import '../services/jadwal_service.dart';
import '../services/notification_service.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class JadwalkuScreen extends StatefulWidget {
  const JadwalkuScreen({super.key});

  @override
  State<JadwalkuScreen> createState() => _JadwalkuScreenState();
}

class _JadwalkuScreenState extends State<JadwalkuScreen> {
  // Data Kalender (Rentang hari yang bisa di-scroll: 7 hari ke belakang, 30 hari ke depan)
  late List<DateTime> _weekDays;
  DateTime _selectedDate = DateTime.now();

  // State untuk Tab
  bool _isJadwalTab = true; // true = Jadwal, false = Tambah

  // Data Jadwal
  List<Map<String, dynamic>> _schedules = [];

  // Form Controllers & State
  final TextEditingController _titleController = TextEditingController();
  DateTime _formDate = DateTime.now();
  TimeOfDay _formTime = TimeOfDay.now();

  // Fitur Baru
  String _repeatOption = 'Tidak'; // 'Tidak', 'Harian', 'Mingguan'
  // Nada dering yang dipilih (null = belum dipilih)
  Map<String, dynamic>? _selectedRingtoneMap;

  // Musik kustom dari file user
  final List<Map<String, dynamic>> _customRingtones = [];

  // Nada dering dari aset aplikasi
  final List<Map<String, dynamic>> _assetRingtones = [];

  // Audio Player
  final AudioPlayer _audioPlayer = AudioPlayer();
  AudioPlayer? _previewPlayer;
  String? _previewingName;

  // Audio Recorder for Custom Voice
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _recordedVoicePath;
  bool _isPlayingRecordedVoice = false;

  @override
  void initState() {
    super.initState();
    // Membuat list tanggal mulai dari 3 hari lalu hingga 30 hari ke depan
    _weekDays = List.generate(
      34,
      (index) => DateTime.now().add(Duration(days: index - 3)),
    );
    _loadAssetRingtones();
    _loadSavedSchedules();
  }

  Future<void> _loadSavedSchedules() async {
    final savedSchedules = await JadwalService().loadSchedules();
    if (mounted) {
      setState(() {
        _schedules = savedSchedules;
      });
    }
  }

  void _loadAssetRingtones() {
    setState(() {
      _assetRingtones.addAll([
        {
          'name': 'Happy Kids Background Music',
          'type': 'asset',
          'path': 'audio/bombinsound-happy-kids-background-music-09-second-499549 (1).mp3',
          'icon': Icons.child_care,
        },
        {
          'name': 'Hey There',
          'type': 'asset',
          'path': 'audio/freesound_community-hey-there-63200.mp3',
          'icon': Icons.notifications_active,
        },
        {
          'name': 'Kids Music',
          'type': 'asset',
          'path': 'audio/oceanframemusic-kids-music-477216.mp3',
          'icon': Icons.music_note,
        },
        {
          'name': 'Oldfashioned Alarm',
          'type': 'asset',
          'path': 'audio/freesound_community-oldfashioned-alarm-34214.mp3',
          'icon': Icons.access_alarm,
        },
        {
          'name': 'Ringtone',
          'type': 'asset',
          'path': 'audio/freesound_community-ringtone-89218.mp3',
          'icon': Icons.phone_android,
        },
      ]);
    });
  }

  void _showPermissionDeniedDialog() {
    // dialog content remains the same...
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFF3B82F6)),
            SizedBox(width: 8),
            Text('Izin Diperlukan'),
          ],
        ),
        content: const Text(
          'Aplikasi membutuhkan izin untuk berfungsi dengan baik. '
          'Buka pengaturan untuk mengizinkan akses.',
          style: TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Nanti Saja'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Buka Pengaturan',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- RECORDING METHODS ---
  Future<void> _toggleRecording() async {
    try {
      if (_isRecording) {
        final path = await _audioRecorder.stop();
        setState(() {
          _isRecording = false;
          _recordedVoicePath = path;
          // Otomatis batal pilih nada dering biasa jika pakai suara kustom
          _selectedRingtoneMap = null;
        });
      } else {
        if (await _audioRecorder.hasPermission()) {
          final directory = await getApplicationDocumentsDirectory();
          final path =
              '${directory.path}/custom_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

          await _audioRecorder.start(
            const RecordConfig(encoder: AudioEncoder.aacLc),
            path: path,
          );

          setState(() {
            _isRecording = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Error toggle recording: $e');
    }
  }

  Future<void> _playRecordedVoice() async {
    if (_recordedVoicePath == null) return;
    if (_isPlayingRecordedVoice) {
      await _audioPlayer.stop();
      setState(() => _isPlayingRecordedVoice = false);
    } else {
      setState(() => _isPlayingRecordedVoice = true);
      await _audioPlayer.play(DeviceFileSource(_recordedVoicePath!));
      _audioPlayer.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _isPlayingRecordedVoice = false);
      });
    }
  }

  void _deleteRecordedVoice() {
    if (_recordedVoicePath != null) {
      final file = File(_recordedVoicePath!);
      if (file.existsSync()) file.deleteSync();
      setState(() {
        _recordedVoicePath = null;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _audioPlayer.dispose();
    _previewPlayer?.dispose();
    super.dispose();
  }

  Future<void> _stopPreview() async {
    await _previewPlayer?.stop();
    await _previewPlayer?.dispose();
    _previewPlayer = null;
    if (mounted) setState(() => _previewingName = null);
  }

  Future<void> _previewRingtone(Map<String, dynamic> r) async {
    await _stopPreview();
    final String name = r['name'] as String;
    final String type = r['type'] as String;
    final String? uri = r['uri'] as String?;
    final String? path = r['path'] as String?;

    setState(() => _previewingName = name);

    try {
      if (type == 'custom' && path != null) {
        _previewPlayer = AudioPlayer();
        await _previewPlayer!.play(DeviceFileSource(path));
        _previewPlayer!.onPlayerComplete.listen((_) {
          if (mounted) setState(() => _previewingName = null);
        });
      } else if (type == 'asset' && path != null) {
        _previewPlayer = AudioPlayer();
        await _previewPlayer!.play(AssetSource(path));
        _previewPlayer!.onPlayerComplete.listen((_) {
          if (mounted) setState(() => _previewingName = null);
        });
        // Auto stop after 5 sec
        Future.delayed(const Duration(seconds: 5), () => _stopPreview());
      } else if (type == 'system_custom' && uri != null) {
        _previewPlayer = AudioPlayer();
        await _previewPlayer!.play(UrlSource(uri));
        _previewPlayer!.onPlayerComplete.listen((_) {
          if (mounted) setState(() => _previewingName = null);
        });
        // Auto stop after 5 sec
        Future.delayed(const Duration(seconds: 5), () => _stopPreview());
      } else if (!kIsWeb) {
        FlutterRingtonePlayer().playRingtone();
        Future.delayed(const Duration(seconds: 3), () {
          FlutterRingtonePlayer().stop();
          if (mounted) setState(() => _previewingName = null);
        });
      }
    } catch (e) {
      debugPrint('Preview error: $e');
      if (mounted) setState(() => _previewingName = null);
    }
  }



  // Memilih musik kustom dari penyimpanan HP
  Future<void> _pickCustomMusic() async {
    try {
      // Minta izin dulu
      PermissionStatus status;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        if (await Permission.audio.status.isGranted) {
          status = PermissionStatus.granted;
        } else {
          status = await Permission.audio.request();
          if (!status.isGranted) {
            status = await Permission.storage.request();
          }
        }
      } else {
        status = await Permission.storage.request();
      }

      if (!status.isGranted) {
        if (mounted && status.isPermanentlyDenied) {
          _showPermissionDeniedDialog();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Izin akses penyimpanan diperlukan!')),
          );
        }
        return;
      }

      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        final fileName = file.name;
        final filePath = file.path;

        if (filePath != null) {
          final exists = _customRingtones.any((r) => r['path'] == filePath);
          final newEntry = {
            'name': '🎵 $fileName',
            'type': 'custom',
            'path': filePath,
            'icon': Icons.library_music,
          };
          setState(() {
            if (!exists) _customRingtones.add(newEntry);
            _selectedRingtoneMap = newEntry;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Musik "$fileName" dipilih sebagai nada dering!'),
                backgroundColor: const Color(0xFF3B82F6),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih musik: $e')),
        );
      }
    }
  }

  // Method buka picker nada dering dalam BottomSheet
  Future<void> _showRingtonePicker() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _RingtonePickerSheet(
        assetRingtones: _assetRingtones,
        customRingtones: _customRingtones,
        selectedMap: _selectedRingtoneMap,
        previewingName: _previewingName,
        onPreview: _previewRingtone,
        onStopPreview: _stopPreview,
        onPickCustomMusic: _pickCustomMusic,
        onSelect: (r) {
          setState(() => _selectedRingtoneMap = r);
          _stopPreview();
          Navigator.pop(ctx);
        },
      ),
    );
  }



  // Menyimpan jadwal ke list
  void _saveSchedule() {
    final isAnonymous = Supabase.instance.client.auth.currentUser?.isAnonymous ?? false;
    if (isAnonymous) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tamu tidak dapat menyimpan jadwal. Silakan daftar/login.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama aktivitas tidak boleh kosong!')),
      );
      return;
    }

    final newDateTime = DateTime(
      _formDate.year,
      _formDate.month,
      _formDate.day,
      _formTime.hour,
      _formTime.minute,
    );

    final ringtone = _selectedRingtoneMap;
    final ringtoneName = _recordedVoicePath != null
        ? 'Instruksi Suara (Kustom)'
        : (ringtone?['name'] ?? 'Default');
    final ringtoneType = _recordedVoicePath != null
        ? 'custom_voice'
        : (ringtone?['type'] ?? 'system_ringtone');
    final customPath = _recordedVoicePath ?? ringtone?['path'];

    RiwayatService().addRiwayat(
      fitur: 'JadwalKu',
      judul: 'Menambah Jadwal',
      deskripsi:
          '${_titleController.text.trim()} pada ${_formTime.format(context)}',
      status: 'Selesai',
    );

    final scheduleId = DateTime.now().millisecondsSinceEpoch.toString();
    final newSchedule = {
      'id': scheduleId,
      'title': _titleController.text.trim(),
      'dateTime': newDateTime,
      'repeatOption': _repeatOption,
      'hiddenDates': <String>[],
      'ringtone': ringtoneName,
      'ringtoneType': ringtoneType,
      'customPath': customPath,
      'uri': ringtone?['uri'],
    };

    setState(() {
      _schedules.add(newSchedule);

      // Pindahkan pilihan kalender ke tanggal yang baru saja ditambahkan
      _selectedDate =
          DateTime(newDateTime.year, newDateTime.month, newDateTime.day);

      // Bersihkan form
      _titleController.clear();
      _formDate = DateTime.now();
      _formTime = TimeOfDay.now();
      _repeatOption = 'Tidak';
      _selectedRingtoneMap = null;
      _recordedVoicePath = null;

      // Pindah ke tab Jadwal
      _isJadwalTab = true;
    });

    // Simpan ke local storage & Jadwalkan Notifikasi
    JadwalService().saveSchedules(_schedules);
    NotificationService().scheduleAlarm(
      id: int.parse(scheduleId.substring(scheduleId.length -
          8)), // Gunakan 8 digit terakhir sebagai ID Integer
      title: 'JadwalKu: ${newSchedule['title']}',
      body: 'Waktunya untuk melakukan kegiatanmu!',
      scheduledDate: newDateTime,
      repeatOption: _repeatOption,
      soundName: customPath,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Jadwal berhasil ditambahkan!'),
        backgroundColor: Color(0xFF3B82F6),
      ),
    );
  }

  void _deleteSchedule(String id) {
    setState(() {
      _schedules.removeWhere((element) => element['id'] == id);
    });

    JadwalService().saveSchedules(_schedules);
    if (id.length >= 8) {
      NotificationService().cancelAlarm(int.parse(id.substring(id.length - 8)));
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Jadwal dihapus')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF), // Latar belakang putih
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            _buildCalendarStrip(),
            const SizedBox(height: 24),
            _buildTabs(),
            const SizedBox(height: 24),
            Expanded(
              child:
                  _isJadwalTab ? _buildScheduleList() : _buildAddScheduleForm(),
            ),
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
        'JadwalKu',
        style: TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
      ),
    );
  }

  Widget _buildCalendarStrip() {
    return SizedBox(
      height: 80,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _weekDays.length,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemBuilder: (context, index) {
          final date = _weekDays[index];
          final isSelected = date.day == _selectedDate.day &&
              date.month == _selectedDate.month &&
              date.year == _selectedDate.year;

          final dayName = _getDayNameIndo(date.weekday);

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedDate = date;
              });
            },
            child: Container(
              width: 60,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF3B82F6)
                      : Colors.grey.shade200,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color:
                          isSelected ? const Color(0xFF3B82F6) : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dayName,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF3B82F6)
                          : Colors.grey.shade400,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Mengubah ke bahasa indonesia
  String _getDayNameIndo(int weekday) {
    const days = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];
    return days[weekday - 1];
  }

  Widget _buildTabs() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => setState(() => _isJadwalTab = true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            decoration: BoxDecoration(
              color: _isJadwalTab
                  ? const Color(0xFF3B82F6)
                  : const Color(0xFFEBF5FF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              'Jadwal',
              style: TextStyle(
                color: _isJadwalTab ? Colors.white : const Color(0xFF3B82F6),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        GestureDetector(
          onTap: () => setState(() => _isJadwalTab = false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            decoration: BoxDecoration(
              color: !_isJadwalTab
                  ? const Color(0xFF3B82F6)
                  : const Color(0xFFEBF5FF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              'Tambah',
              style: TextStyle(
                color: !_isJadwalTab ? Colors.white : const Color(0xFF3B82F6),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleList() {
    // Filter jadwal sesuai tanggal yang dipilih di kalender
    final dailySchedules = _schedules.where((s) {
      final DateTime dt = s['dateTime'];
      final String repeat = s['repeatOption'] ?? 'Tidak';
      final hidden = (s['hiddenDates'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      final calDate =
          DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
      final startDate = DateTime(dt.year, dt.month, dt.day);

      if (hidden.contains(calDate.toIso8601String())) {
        return false;
      }

      if (calDate.isBefore(startDate)) {
        return false;
      }

      if (repeat == 'Harian') {
        return true;
      } else if (repeat == 'Mingguan') {
        return calDate.weekday == startDate.weekday;
      }

      return dt.day == _selectedDate.day &&
          dt.month == _selectedDate.month &&
          dt.year == _selectedDate.year;
    }).toList();

    // Urutkan berdasarkan waktu paling awal
    dailySchedules.sort((a, b) {
      final DateTime dtA = a['dateTime'];
      final DateTime dtB = b['dateTime'];
      return dtA.compareTo(dtB);
    });

    if (dailySchedules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              'Belum ada kegiatan.\nPilih tab "Tambah" untuk membuat jadwal.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 16, height: 1.5),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: dailySchedules.length,
      itemBuilder: (context, index) {
        final schedule = dailySchedules[index];
        return _buildScheduleCard(schedule);
      },
    );
  }

  Widget _buildScheduleCard(Map<String, dynamic> schedule) {
    final DateTime dt = schedule['dateTime'];
    // Format waktu agar 06:00
    final timeString =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    return Dismissible(
      key: Key(schedule['id'] + _selectedDate.toIso8601String()),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        child: const Icon(Icons.check_circle_outline,
            color: Colors.white, size: 30),
      ),
      confirmDismiss: (direction) async {
        final repeat = schedule['repeatOption'] ?? 'Tidak';
        if (repeat != 'Tidak') {
          return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Kegiatan Berulang'),
              content: const Text(
                  'Apakah Anda ingin menandai selesai untuk HARI INI saja, atau menghapus SELURUH jadwal ini?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      final hidden = (schedule['hiddenDates'] as List<dynamic>?)
                              ?.map((e) => e.toString())
                              .toList() ??
                          [];
                      final dateStr = DateTime(_selectedDate.year,
                              _selectedDate.month, _selectedDate.day)
                          .toIso8601String();
                      if (!hidden.contains(dateStr)) hidden.add(dateStr);
                      schedule['hiddenDates'] = hidden;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Selesai untuk hari ini')));
                    Navigator.pop(context,
                        false); // Return false so it doesn't dismiss visually since we rebuilt the list
                  },
                  child: const Text('Hari Ini Saja'),
                ),
                ElevatedButton(
                  onPressed: () {
                    _deleteSchedule(schedule['id']);
                    Navigator.pop(context, false);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: const Text('Hapus Semua',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          );
        }
        return true;
      },
      onDismissed: (direction) {
        _deleteSchedule(schedule['id']);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F6FF), // Background biru sangat muda
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Indikator garis vertikal
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6), // Garis biru
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 16),
            // Konten Tengah
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        schedule['title'],
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      if (schedule['repeatOption'] != 'Tidak' &&
                          schedule['repeatOption'] != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: schedule['repeatOption'] == 'Harian'
                                ? const Color(0xFFF87171)
                                : const Color(0xFF4CAF50),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                              schedule['repeatOption'] == 'Harian'
                                  ? 'Setiap Hari'
                                  : 'Setiap Minggu',
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nada: ${schedule['ringtone'] ?? 'Default'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: const Color(0xFF3B82F6).withOpacity(0.8),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Waktu',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeString,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
            // Tombol Ikon Waktu di kanan
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: Color(0xFF2C74E3),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.access_time_filled,
                color: Colors.white,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HELPER UNTUK CUPERTINO TIME PICKER ---
  Future<TimeOfDay?> _showCupertinoTimePicker(
      BuildContext context, TimeOfDay initialTime) async {
    TimeOfDay? selectedTime;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (BuildContext builder) {
        return SizedBox(
          height: 300,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal',
                            style: TextStyle(color: Colors.grey))),
                    const Text('Pilih Waktu',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1A1A))),
                    TextButton(
                        onPressed: () =>
                            Navigator.pop(context, selectedTime ?? initialTime),
                        child: const Text('Simpan',
                            style: TextStyle(
                                color: Color(0xFF3B82F6),
                                fontWeight: FontWeight.bold))),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  initialDateTime: DateTime(
                      2000, 1, 1, initialTime.hour, initialTime.minute),
                  use24hFormat: true,
                  onDateTimeChanged: (DateTime newDateTime) {
                    selectedTime = TimeOfDay.fromDateTime(newDateTime);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    return selectedTime ??
        initialTime; // Jika tidak diubah, kembalikan nilai awal
  }

  // --- HELPER UNTUK BULK ADD 5 JADWAL ---
  void _showBulkAddBottomSheet() {
    List<Map<String, dynamic>> bulkItems = [
      {
        'titleCtrl': TextEditingController(text: ' '),
        'time': const TimeOfDay(hour: 6, minute: 0)
      },
      {
        'titleCtrl': TextEditingController(text: ''),
        'time': const TimeOfDay(hour: 6, minute: 30)
      },
      {
        'titleCtrl': TextEditingController(text: ''),
        'time': const TimeOfDay(hour: 7, minute: 0)
      },
      {
        'titleCtrl': TextEditingController(text: ''),
        'time': const TimeOfDay(hour: 12, minute: 0)
      },
      {
        'titleCtrl': TextEditingController(text: ''),
        'time': const TimeOfDay(hour: 20, minute: 0)
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Buat 5 Jadwal Sekaligus',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1A1A))),
                    const SizedBox(height: 8),
                    const Text(
                        'Pilih nada dering yang akan digunakan untuk 5 jadwal ini:',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () async {
                        await _showRingtonePicker();
                        setModalState(() {});
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: _selectedRingtoneMap != null
                              ? const Color(0xFFEBF5FF)
                              : const Color(0xFFF9F9F9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedRingtoneMap != null
                                ? const Color(0xFF3B82F6)
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _selectedRingtoneMap != null
                                  ? (_selectedRingtoneMap!['icon'] as IconData? ?? Icons.music_note)
                                  : Icons.music_note_outlined,
                              color: _selectedRingtoneMap != null
                                  ? const Color(0xFF3B82F6)
                                  : Colors.grey,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _recordedVoicePath != null
                                    ? 'Instruksi Suara (Kustom)'
                                    : (_selectedRingtoneMap?['name'] ?? 'Pilih Nada Dering (Default)'),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _selectedRingtoneMap != null
                                      ? const Color(0xFF3B82F6)
                                      : Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: _selectedRingtoneMap != null
                                  ? const Color(0xFF3B82F6)
                                  : Colors.grey.shade400,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ...bulkItems.map((item) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller:
                                    item['titleCtrl'] as TextEditingController,
                                decoration: InputDecoration(
                                  labelText: 'Aktivitas',
                                  filled: true,
                                  fillColor: const Color(0xFFF9F9F9),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                          color: Colors.grey.shade300)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: InkWell(
                                onTap: () async {
                                  final selected =
                                      await _showCupertinoTimePicker(
                                          context, item['time'] as TimeOfDay);
                                  if (selected != null) {
                                    setModalState(
                                        () => item['time'] = selected);
                                  }
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: InputDecorator(
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: const Color(0xFFEBF5FF),
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide.none),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${(item['time'] as TimeOfDay).hour.toString().padLeft(2, '0')}:${(item['time'] as TimeOfDay).minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF3B82F6)),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _saveBulkSchedules(bulkItems);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF3B82F6),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Simpan 5 Jadwal',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _saveBulkSchedules(List<Map<String, dynamic>> items) {
    int savedCount = 0;

    for (var item in items) {
      final ctrl = item['titleCtrl'] as TextEditingController;
      final time = item['time'] as TimeOfDay;
      final titleText = ctrl.text.trim();

      if (titleText.isEmpty) continue; // Skip jika kosong

      final newDateTime = DateTime(
        _formDate.year,
        _formDate.month,
        _formDate.day,
        time.hour,
        time.minute,
      );

      final ringtone = _selectedRingtoneMap;
      final ringtoneName = _recordedVoicePath != null
          ? 'Instruksi Suara (Kustom)'
          : (ringtone?['name'] ?? 'Default');
      final ringtoneType = _recordedVoicePath != null
          ? 'custom_voice'
          : (ringtone?['type'] ?? 'system_ringtone');
      final customPath = _recordedVoicePath ?? ringtone?['path'];

      RiwayatService().addRiwayat(
        fitur: 'JadwalKu',
        judul: 'Menambah Jadwal',
        deskripsi: '$titleText pada ${time.format(context)}',
        status: 'Selesai',
      );

      // Pakai delay 1 ms di millis untuk memastikan ID unik (meski berjalan sangat cepat di loop)
      final scheduleId = '${DateTime.now().millisecondsSinceEpoch}_$savedCount';

      final newSchedule = {
        'id': scheduleId,
        'title': titleText,
        'dateTime': newDateTime,
        'repeatOption': _repeatOption,
        'hiddenDates': <String>[],
        'ringtone': ringtoneName,
        'ringtoneType': ringtoneType,
        'customPath': customPath,
        'uri': ringtone?['uri'],
      };

      _schedules.add(newSchedule);
      savedCount++;

      // Jadwalkan Notifikasi
      // Menggunakan kombinasi waktu dan hash agar ID integer unik
      final intId = (newDateTime.millisecondsSinceEpoch ~/ 1000) % 2147483647;
      NotificationService().scheduleAlarm(
        id: intId,
        title: 'JadwalKu: $titleText',
        body: 'Waktunya untuk melakukan kegiatanmu!',
        scheduledDate: newDateTime,
        repeatOption: _repeatOption,
        soundName: customPath,
      );
    }

    if (savedCount > 0) {
      setState(() {
        _isJadwalTab = true;
      });
      JadwalService().saveSchedules(_schedules);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$savedCount jadwal berhasil ditambahkan!'),
          backgroundColor: const Color(0xFF4CAF50),
        ),
      );
    }
  }

  Widget _buildAddScheduleForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TOMBOL BUAT 5 JADWAL
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showBulkAddBottomSheet,
              icon: const Icon(Icons.auto_awesome, color: Colors.white),
              label: const Text('Buat 5 Jadwal Sekaligus',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A3A8C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),

          const Text(
            'Tambah Kegiatan Baru (Manual)',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 24),

          // Field Nama Aktivitas
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'Nama Aktivitas',
              hintText: 'Misal: Sikat Gigi',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide:
                    const BorderSide(color: Color(0xFF3B82F6), width: 2),
              ),
              filled: true,
              fillColor: const Color(0xFFF9F9F9),
              prefixIcon: const Icon(Icons.edit_note, color: Colors.grey),
            ),
          ),
          const SizedBox(height: 20),

          // Row untuk Tanggal dan Waktu
          Row(
            children: [
              // Field Tanggal
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: _formDate,
                      firstDate:
                          DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      builder: (context, child) {
                        return Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: const ColorScheme.light(
                              primary:
                                  Color(0xFF3B82F6), // Header background color
                              onPrimary: Colors.white, // Header text color
                              onSurface: Colors.black, // Body text color
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (selected != null) {
                      setState(() => _formDate = selected);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Tanggal',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9F9F9),
                      prefixIcon: const Icon(Icons.calendar_today,
                          color: Colors.grey, size: 20),
                    ),
                    child: Text(
                      '${_formDate.day}/${_formDate.month}/${_formDate.year}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Field Waktu
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final selected =
                        await _showCupertinoTimePicker(context, _formTime);
                    if (selected != null) {
                      setState(() => _formTime = selected);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Waktu',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9F9F9),
                      prefixIcon: const Icon(Icons.access_time,
                          color: Colors.grey, size: 20),
                    ),
                    child: Text(
                      '${_formTime.hour.toString().padLeft(2, '0')}:${_formTime.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Opsi Pengulangan
          const Text(
            'Pengulangan',
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1A1A)),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F9F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _repeatOption,
                isExpanded: true,
                icon: const Icon(Icons.repeat, color: Colors.grey),
                items: const [
                  DropdownMenuItem(
                      value: 'Tidak',
                      child: Text('Tidak Berulang',
                          style: TextStyle(fontWeight: FontWeight.w600))),
                  DropdownMenuItem(
                      value: 'Harian',
                      child: Text('Ulangi Setiap Hari',
                          style: TextStyle(fontWeight: FontWeight.w600))),
                  DropdownMenuItem(
                      value: 'Mingguan',
                      child: Text('Ulangi Setiap Minggu',
                          style: TextStyle(fontWeight: FontWeight.w600))),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _repeatOption = val);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ===== NADA DERING SECTION =====
          const Text(
            'Nada Dering',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 10),

          // Tombol pilih nada dering
          GestureDetector(
            onTap: _showRingtonePicker,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: _selectedRingtoneMap != null
                    ? const Color(0xFFEBF5FF)
                    : const Color(0xFFF9F9F9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _selectedRingtoneMap != null
                      ? const Color(0xFF3B82F6)
                      : Colors.grey.shade300,
                  width: _selectedRingtoneMap != null ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _selectedRingtoneMap != null
                          ? const Color(0xFF3B82F6)
                          : Colors.grey.shade200,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _selectedRingtoneMap != null
                          ? (_selectedRingtoneMap!['icon'] as IconData? ??
                              Icons.music_note)
                          : Icons.music_note_outlined,
                      color: _selectedRingtoneMap != null
                          ? Colors.white
                          : Colors.grey,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedRingtoneMap != null
                              ? 'Nada Dering Dipilih'
                              : 'Belum dipilih',
                          style: TextStyle(
                            fontSize: 12,
                            color: _selectedRingtoneMap != null
                                ? const Color(0xFF3B82F6)
                                : Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedRingtoneMap?['name'] ??
                              'Ketuk untuk memilih nada dering',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: _selectedRingtoneMap != null
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: _selectedRingtoneMap != null
                                ? const Color(0xFF1A1A1A)
                                : Colors.grey.shade500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: _selectedRingtoneMap != null
                        ? const Color(0xFF3B82F6)
                        : Colors.grey.shade400,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ===== SUARA ORANG TUA SECTION =====
          const Text(
            'Instruksi Suara (Kustom)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isRecording
                  ? const Color(0xFFF87171).withOpacity(0.1)
                  : const Color(0xFFF9F9F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isRecording
                    ? const Color(0xFFF87171)
                    : (_recordedVoicePath != null
                        ? const Color(0xFF3B82F6)
                        : Colors.grey.shade300),
                width: _isRecording || _recordedVoicePath != null ? 2 : 1,
              ),
            ),
            child: Column(
              children: [
                if (_recordedVoicePath == null)
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _toggleRecording,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: _isRecording
                                ? const Color(0xFFF87171)
                                : const Color(0xFF3B82F6),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isRecording
                                ? Icons.stop_rounded
                                : Icons.mic_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isRecording
                                  ? 'Sedang Merekam...'
                                  : 'Rekam Instruksi',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: _isRecording
                                    ? const Color(0xFFF87171)
                                    : const Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isRecording
                                  ? 'Ketuk lagi untuk berhenti'
                                  : 'Gunakan suara Anda sebagai alarm',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _playRecordedVoice,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                            color: Color(0xFF3B82F6),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isPlayingRecordedVoice
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Suara Berhasil Direkam',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3B82F6),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Ini akan membatalkan nada dering biasa',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _deleteRecordedVoice,
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 40),

          // Tombol Simpan
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _saveSchedule,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6), // Warna biru ungu
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
                shadowColor: const Color(0xFF3B82F6).withOpacity(0.5),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Simpan Jadwal',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _titleController.clear();
                        _formDate = DateTime.now();
                        _formTime = TimeOfDay.now();
                        _repeatOption = 'Tidak';
                        _selectedRingtoneMap = null;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF3B82F6),
                      side: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Reset',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEBF5FF),
                      foregroundColor: const Color(0xFF1A3A8C),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Ke Home',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// ============================================================
// Ringtone Picker Sheet Widget
// ============================================================
class _RingtonePickerSheet extends StatefulWidget {
  final List<Map<String, dynamic>> assetRingtones;
  final List<Map<String, dynamic>> customRingtones;
  final Map<String, dynamic>? selectedMap;
  final String? previewingName;
  final Future<void> Function(Map<String, dynamic>) onPreview;
  final Future<void> Function() onStopPreview;
  final Future<void> Function() onPickCustomMusic;
  final void Function(Map<String, dynamic>) onSelect;

  const _RingtonePickerSheet({
    required this.assetRingtones,
    required this.customRingtones,
    required this.selectedMap,
    required this.previewingName,
    required this.onPreview,
    required this.onStopPreview,
    required this.onPickCustomMusic,
    required this.onSelect,
  });

  @override
  State<_RingtonePickerSheet> createState() => _RingtonePickerSheetState();
}

class _RingtonePickerSheetState extends State<_RingtonePickerSheet> {
  int _tabIndex = 0; // 0 = Nada Aplikasi, 1 = Musik Saya

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Title
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.library_music,
                          color: Color(0xFF3B82F6), size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Pilih Nada Dering',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A1A)),
                    ),
                  ],
                ),
              ),
              // Tab bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEBF5FF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      _tabButton('📳 Nada Aplikasi', 0),
                      _tabButton('🎵 Musik Saya', 1),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Content
              Expanded(
                child: _tabIndex == 0
                    ? _buildAssetRingtonesTab(scrollController)
                    : _buildCustomMusicTab(scrollController),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tabButton(String label, int idx) {
    final isActive = _tabIndex == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF3B82F6) : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: isActive ? Colors.white : const Color(0xFF3B82F6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssetRingtonesTab(ScrollController sc) {
    if (widget.assetRingtones.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFF3B82F6).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.music_off,
                    size: 40, color: Color(0xFF3B82F6)),
              ),
              const SizedBox(height: 20),
              const Text(
                'Belum Ada Nada Dering',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Tambahkan file musik Anda ke folder assets/audio/ lalu daftarkan di pubspec.yaml',
                style: TextStyle(
                    fontSize: 13, color: Colors.grey.shade600, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: sc,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      itemCount: widget.assetRingtones.length,
      itemBuilder: (context, index) {
        final r = widget.assetRingtones[index];
        final name = r['name'] as String;
        final isSelected = widget.selectedMap?['name'] == name;
        final isPreviewing = widget.previewingName == name;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFEBF5FF) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  isSelected ? const Color(0xFF3B82F6) : Colors.grey.shade200,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color:
                    isSelected ? const Color(0xFF3B82F6) : Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.music_note,
                color: isSelected ? Colors.white : Colors.grey.shade400,
                size: 20,
              ),
            ),
            title: Text(
              name,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF3B82F6)
                    : const Color(0xFF1A1A1A),
                fontSize: 14,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Tombol preview
                GestureDetector(
                  onTap: () {
                    if (isPreviewing) {
                      widget.onStopPreview();
                    } else {
                      widget.onPreview(r);
                    }
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isPreviewing
                          ? const Color(0xFFF87171).withOpacity(0.2)
                          : const Color(0xFF3B82F6).withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPreviewing
                          ? Icons.stop_circle_outlined
                          : Icons.play_circle_outline,
                      color: isPreviewing
                          ? const Color(0xFFF87171)
                          : const Color(0xFF3B82F6),
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Checkmark
                if (isSelected)
                  const Icon(Icons.check_circle,
                      color: Color(0xFF3B82F6), size: 22)
                else
                  Icon(Icons.circle_outlined,
                      color: Colors.grey.shade300, size: 22),
              ],
            ),
            onTap: () => widget.onSelect(r),
          ),
        );
      },
    );
  }

  Widget _buildCustomMusicTab(ScrollController sc) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Tombol tambah musik
          GestureDetector(
            onTap: widget.onPickCustomMusic,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF7B61FF)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle, color: Colors.white, size: 22),
                  SizedBox(width: 10),
                  Text(
                    'Pilih Musik dari HP',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.customRingtones.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.library_music_outlined,
                        size: 60, color: Colors.grey.shade300),
                    const SizedBox(height: 12),
                    Text(
                      'Belum ada musik dipilih',
                      style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ketuk tombol di atas untuk memilih\nfile musik dari penyimpanan HP',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 12,
                          height: 1.5),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                controller: sc,
                itemCount: widget.customRingtones.length,
                itemBuilder: (context, index) {
                  final r = widget.customRingtones[index];
                  final name = r['name'] as String;
                  final isSelected = widget.selectedMap?['name'] == name;
                  final isPreviewing = widget.previewingName == name;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color:
                          isSelected ? const Color(0xFFEBF5FF) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF3B82F6)
                            : Colors.grey.shade200,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 2),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFF7B61FF).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.library_music,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF7B61FF),
                          size: 20,
                        ),
                      ),
                      title: Text(
                        name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFF1A1A1A),
                          fontSize: 14,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () {
                              if (isPreviewing) {
                                widget.onStopPreview();
                              } else {
                                widget.onPreview(r);
                              }
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isPreviewing
                                    ? const Color(0xFFF87171).withOpacity(0.2)
                                    : const Color(0xFF7B61FF).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isPreviewing
                                    ? Icons.stop_circle_outlined
                                    : Icons.play_circle_outline,
                                color: isPreviewing
                                    ? const Color(0xFFF87171)
                                    : const Color(0xFF7B61FF),
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isSelected)
                            const Icon(Icons.check_circle,
                                color: Color(0xFF3B82F6), size: 22)
                          else
                            Icon(Icons.circle_outlined,
                                color: Colors.grey.shade300, size: 22),
                        ],
                      ),
                      onTap: () => widget.onSelect(r),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
