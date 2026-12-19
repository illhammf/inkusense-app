import 'package:flutter/material.dart';

import '../models/child_profile.dart';
import '../services/child_gate.dart';
import 'home_screen.dart';
import 'pilih_anak_screen.dart';
import 'welcome_profile_screen.dart';

/// Layar singkat setelah login: memastikan ada anak aktif, lalu ke Home.
///
/// Belum punya anak: buat profil (boleh "Nanti saja"). Satu anak: dipilih
/// otomatis. Lebih dari satu: pilihan. Tamu, offline, atau gagal memuat tetap
/// berakhir di Home, jadi layar ini tidak pernah mengunci pengguna.
class ChildGateScreen extends StatefulWidget {
  final String nama;
  final ChildGateMode mode;

  /// Daftar anak yang sudah diketahui, misalnya dari pemeriksaan latar
  /// belakang yang menemukan anak aktif sudah tidak ada.
  final List<ChildProfile>? preloaded;

  final ChildGate? gate;

  const ChildGateScreen({
    super.key,
    required this.nama,
    this.mode = ChildGateMode.afterLogin,
    this.preloaded,
    this.gate,
  });

  @override
  State<ChildGateScreen> createState() => _ChildGateScreenState();
}

class _ChildGateScreenState extends State<ChildGateScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final gate = widget.gate ?? ChildGate();
    ChildGateOutcome outcome;
    try {
      outcome = await gate.decide(widget.mode, preloaded: widget.preloaded);
    } catch (_) {
      outcome = const GoHome(notice: ChildGate.loadFailedNotice);
    }
    if (!mounted) return;

    switch (outcome) {
      case GoHome(:final notice, :final backgroundCheck):
        _goHome(notice: notice, backgroundCheck: backgroundCheck);
      case ShowCreate(:final known):
        await Navigator.of(context).push<ChildProfile>(
          MaterialPageRoute(
            builder: (_) =>
                WelcomeProfileScreen(knownChildren: known, fromGate: true),
          ),
        );
        if (mounted) _goHome();
      case ShowPicker(:final children):
        await Navigator.of(context).push<ChildProfile>(
          MaterialPageRoute(
            builder: (_) =>
                PilihAnakScreen(initialChildren: children, fromGate: true),
          ),
        );
        if (mounted) _goHome();
    }
  }

  void _goHome({
    String? notice,
    Future<List<ChildProfile>?>? backgroundCheck,
  }) {
    if (notice != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(notice),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
        ),
      );
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          nama: widget.nama,
          activeChildCheck: backgroundCheck,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/logo_inkusense.png',
                  width: 160,
                  height: 160,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox(height: 160),
                ),
                const SizedBox(height: 24),
                const CircularProgressIndicator(color: Color(0xFF2C74E3)),
                const SizedBox(height: 16),
                const Text(
                  'Menyiapkan profil anak…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Color(0xFF555555)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
