
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:alarm/alarm.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'constants/app_constants.dart';
import 'screens/splash_screen.dart';
import 'screens/alarm_ring_screen.dart';
import 'services/notification_service.dart';
import 'services/jadwal_service.dart';
import 'services/backend_status.dart';

import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/ingatku/data/datasources/ingatku_local_datasource.dart';
import 'features/ingatku/data/datasources/ingatku_remote_datasource.dart';
import 'features/ingatku/data/repositories/ingatku_repository_impl.dart';
import 'features/ingatku/presentation/providers/ingatku_provider.dart';

final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Alarm
  await Alarm.init();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Load environment file secara opsional.
  try {
    await dotenv.load(
      fileName: '.env',
      isOptional: true,
    );
  } catch (e) {
    debugPrint('ENV tidak berhasil dimuat: $e');
  }

  // Initialize Supabase hanya jika kredensial tersedia.
  final supabaseUrl = AppConstants.supabaseUrl.trim();
  final supabaseAnonKey = AppConstants.supabaseAnonKey.trim();

  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );

      BackendStatus.isSupabaseAvailable = true;
      debugPrint('Supabase berhasil diinisialisasi.');
    } catch (e) {
      BackendStatus.isSupabaseAvailable = false;
      debugPrint('Supabase tidak tersedia: $e');
    }
  } else {
    BackendStatus.isSupabaseAvailable = false;
    debugPrint('Mode offline aktif: konfigurasi Supabase belum tersedia.');
  }

  // Initialize Notifications
  final notificationService = NotificationService();
  await notificationService.init();
  await notificationService.requestPermissions();

  // Initialize SharedPreferences
  final sharedPrefs = await SharedPreferences.getInstance();

  // Initialize Ingatku Provider.
  // Jika Supabase tidak tersedia, gunakan cache lokal.
  final repository = IngatkuRepositoryImpl(
    remoteDataSource: BackendStatus.isSupabaseAvailable
        ? IngatkuRemoteDataSourceImpl(
            supabaseClient: Supabase.instance.client,
          )
        : null,
    localDataSource: IngatkuLocalDataSourceImpl(
      sharedPreferences: sharedPrefs,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => IngatkuProvider(
            repository: repository,
          )..syncBackground(),
        ),
      ],
      child: const InkuSenseApp(),
    ),
  );
}

class InkuSenseApp extends StatefulWidget {
  const InkuSenseApp({super.key});

  @override
  State<InkuSenseApp> createState() => _InkuSenseAppState();
}

class _InkuSenseAppState extends State<InkuSenseApp> {
  @override
  void initState() {
    super.initState();
    _listenToAlarms();
  }

  void _listenToAlarms() {
    Alarm.ringStream.stream.listen((alarmSettings) async {
      // Find the corresponding schedule from JadwalService.
      final schedules = await JadwalService().loadSchedules();

      Map<String, dynamic>? matchedSchedule;

      for (var s in schedules) {
        final sid = s['id'] as String;
        final intId = int.tryParse(
          sid.substring(
            sid.length > 8 ? sid.length - 8 : 0,
          ),
        );

        if (intId == alarmSettings.id) {
          matchedSchedule = s;
          break;
        }
      }

      if (matchedSchedule != null &&
          navigatorKey.currentContext != null) {
        // Mencegah penumpukan layar alarm.
        Navigator.of(navigatorKey.currentContext!).push(
          MaterialPageRoute(
            builder: (context) => AlarmRingScreen(
              schedule: matchedSchedule!,
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InkuSense',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Container(
          color: Colors.grey[900],
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: child,
            ),
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}
