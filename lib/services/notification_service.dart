import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:alarm/alarm.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta')); // Default to Jakarta time

    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    
    // For iOS/Web, simple initialization
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('Notification clicked: ${response.payload}');
      },
    );
  }

  Future<void> requestPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
          flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        await androidImplementation.requestNotificationsPermission();
        await androidImplementation.requestExactAlarmsPermission();
      }
    }
  }

  Future<void> scheduleAlarm({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String repeatOption = 'Tidak',
    String? soundName,
  }) async {
    // If time is in the past for a non-repeating alarm, don't schedule it.
    if (scheduledDate.isBefore(DateTime.now()) && repeatOption == 'Tidak') {
      if (DateTime.now().difference(scheduledDate).inMinutes < 1) {
        // Jika beda kurang dari semenit, mungkin user sedang tes. Tambahkan 5 detik ke depan.
        scheduledDate = DateTime.now().add(const Duration(seconds: 5));
      } else {
        return;
      }
    }

    if (scheduledDate.isBefore(DateTime.now()) && repeatOption == 'Harian') {
       scheduledDate = scheduledDate.add(const Duration(days: 1));
    } else if (scheduledDate.isBefore(DateTime.now()) && repeatOption == 'Mingguan') {
       scheduledDate = scheduledDate.add(const Duration(days: 7));
    }

    String? audioPath = soundName;
    
    // Default fallback if no sound is selected
    if (audioPath == null || audioPath.isEmpty) {
      audioPath = 'assets/audio/freesound_community-hey-there-63200.mp3';
    } else if (audioPath.contains('audio/')) {
      audioPath = 'assets/$audioPath';
    }

    final alarmSettings = AlarmSettings(
      id: id,
      dateTime: scheduledDate,
      assetAudioPath: audioPath,
      loopAudio: true,
      vibrate: true,
      androidFullScreenIntent: true,
      volumeSettings: const VolumeSettings.fixed(volume: null),
      notificationSettings: NotificationSettings(
        title: title,
        body: body,
        stopButton: 'Oke',
        icon: 'ic_launcher',
      ),
    );

    await Alarm.set(alarmSettings: alarmSettings);
  }

  Future<void> cancelAlarm(int id) async {
    await Alarm.stop(id);
  }
}
