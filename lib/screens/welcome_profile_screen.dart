import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/child_profile.dart';
import '../services/active_child_store.dart';
import '../services/child_profile_service.dart';
import '../services/supabase_service.dart';

/// Layar membuat profil anak. Hanya meminta nama panggilan: tanpa usia atau
/// diagnosis (`DATABASE_DESIGN.md` 6.1).
///
/// Ditutup dengan hasil [ChildProfile] (anak baru, sudah menjadi anak aktif)
/// atau `null` (Nanti saja / Batal).
class WelcomeProfileScreen extends StatefulWidget {
  /// Daftar anak sebelum membuat profil. Bila koneksi putus saat membuat,
  /// daftar dimuat ulang dan dibandingkan dengan ini untuk memastikan apakah
  /// profil ternyata sudah tersimpan. `null` = dimuat dulu sebelum membuat.
  final List<ChildProfile>? knownChildren;

  /// Dibuka dari gerbang setelah login: tombol "Nanti saja" diingat per akun.
  final bool fromGate;

  const WelcomeProfileScreen({
    super.key,
    this.knownChildren,
    this.fromGate = false,
  });

  @override
  State<WelcomeProfileScreen> createState() => _WelcomeProfileScreenState();
}

class _WelcomeProfileScreenState extends State<WelcomeProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _service = ChildProfileService();
  final _store = const ActiveChildStore();

  Set<String>? _knownIds;
  bool _busy = false;

  /// True setelah koneksi putus saat membuat dan daftar anak belum berhasil
  /// dimuat ulang. Selama itu pengguna tidak boleh mencoba membuat lagi.
  bool _mustCheckAgain = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _knownIds = widget.knownChildren?.map((c) => c.id).toSet();
  }

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  void _setBusy(bool value, {String? message}) {
    if (!mounted) return;
    setState(() {
      _busy = value;
      _message = message;
    });
  }

  Future<void> _finish(ChildProfile child) async {
    final user = SupabaseService().currentUser;
    if (user != null) await _store.set(user.id, child);
    if (mounted) Navigator.of(context).pop(child);
  }

  Future<void> _onSimpan() async {
    if (_busy || _mustCheckAgain) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final name = _namaController.text.trim();
    _setBusy(true);

    if (_knownIds == null) {
      try {
        _knownIds = (await _service.listChildren()).map((c) => c.id).toSet();
      } on ChildProfileException catch (e) {
        _setBusy(false, message: e.message);
        return;
      }
    }

    try {
      final child = await _service.createChild(name);
      await _finish(child);
    } on ChildProfileException catch (e) {
      if (e.kind == ChildProfileError.connection) {
        await _checkWhetherCreated(name);
      } else {
        _setBusy(false, message: e.message);
      }
    }
  }

  /// RPC tidak diulang otomatis. Setelah koneksi putus, daftar anak dimuat
  /// ulang lebih dulu: bila profil ternyata sudah tersimpan, profil itu dipakai.
  Future<void> _checkWhetherCreated(String name) async {
    _setBusy(true, message: 'Memeriksa apakah profil sudah tersimpan…');
    try {
      final children = await _service.listChildren();
      final known = _knownIds ?? const <String>{};
      final added = children.where((c) => !known.contains(c.id)).toList();
      if (added.isNotEmpty) {
        final sameName = added.where((c) => c.displayName == name);
        await _finish(sameName.isNotEmpty ? sameName.last : added.last);
        return;
      }
      _knownIds = children.map((c) => c.id).toSet();
      _mustCheckAgain = false;
      _setBusy(
        false,
        message: 'Koneksi terputus dan profil belum tersimpan. '
            'Silakan coba simpan lagi.',
      );
    } on ChildProfileException {
      _mustCheckAgain = true;
      _setBusy(
        false,
        message: 'Koneksi terputus. Belum bisa dipastikan apakah profil sudah '
            'tersimpan. Periksa koneksi, lalu ketuk PERIKSA ULANG.',
      );
    }
  }

  Future<void> _onNantiSaja() async {
    if (_busy) return;
    final user = SupabaseService().currentUser;
    if (widget.fromGate && user != null) {
      await _store.setSetupSkipped(user.id);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // Layar mengecil saat keyboard muncul; isi digulir dari bawah sehingga
      // kolom nama dan tombol tetap terlihat di atas keyboard.
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
            final logoSize = (constraints.maxHeight * 0.28).clamp(0.0, 200.0);
            final showLogo = !keyboardOpen && logoSize >= 72;

            return SingleChildScrollView(
              reverse: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          keyboardOpen ? 16 : 40,
                          24,
                          keyboardOpen ? 8 : 16,
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'Kenalan Dulu Yuk!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                                letterSpacing: 0.5,
                              ),
                            ),
                            if (showLogo) ...[
                              const SizedBox(height: 16),
                              Image.asset(
                                'assets/images/logo_inkusense.png',
                                width: logoSize,
                                height: logoSize,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                  Icons.image_not_supported,
                                  size: logoSize / 2,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _BottomCard(
                        formKey: _formKey,
                        namaController: _namaController,
                        compact: keyboardOpen,
                        busy: _busy,
                        mustCheckAgain: _mustCheckAgain,
                        message: _message,
                        fromGate: widget.fromGate,
                        onSimpan: _onSimpan,
                        onCheckAgain: () => _checkWhetherCreated(
                          _namaController.text.trim(),
                        ),
                        onNantiSaja: _onNantiSaja,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BottomCard extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController namaController;
  final bool compact;
  final bool busy;
  final bool mustCheckAgain;
  final String? message;
  final bool fromGate;
  final VoidCallback onSimpan;
  final VoidCallback onCheckAgain;
  final VoidCallback onNantiSaja;

  const _BottomCard({
    required this.formKey,
    required this.namaController,
    required this.compact,
    required this.busy,
    required this.mustCheckAgain,
    required this.message,
    required this.fromGate,
    required this.onSimpan,
    required this.onCheckAgain,
    required this.onNantiSaja,
  });

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 12.0 : 24.0;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(30, compact ? 20 : 40, 30, compact ? 8 : 24),
      decoration: const BoxDecoration(
        color: Color(0xFF3B82F6), // Biru Terang InkuSense
        borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('child_name_field'),
              controller: namaController,
              enabled: !busy && !mustCheckAgain,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => onSimpan(),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r"[\p{L}\p{M} .'\-]", unicode: true),
                ),
                LengthLimitingTextInputFormatter(
                  ChildProfileService.maxNameLength,
                ),
              ],
              validator: ChildProfileService.validateName,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              cursorColor: Colors.white,
              decoration: const InputDecoration(
                labelText: 'Nama panggilan anak',
                labelStyle: TextStyle(color: Colors.white70, fontSize: 15),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white54),
                ),
                disabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white38),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white, width: 2),
                ),
                errorBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.orangeAccent),
                ),
                focusedErrorBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.orangeAccent, width: 2),
                ),
                errorStyle: TextStyle(color: Colors.white, fontSize: 12),
                errorMaxLines: 3,
                contentPadding: EdgeInsets.only(bottom: 8),
              ),
            ),
            if (message != null) ...[
              SizedBox(height: compact ? 8 : 12),
              Text(
                message!,
                key: const Key('child_form_message'),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
            SizedBox(height: gap),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: ElevatedButton(
                key: const Key('child_save_button'),
                onPressed: busy ? null : (mustCheckAgain ? onCheckAgain : onSimpan),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A3A8C), // Biru Gelap
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF1A3A8C).withValues(alpha: 0.6),
                  disabledForegroundColor: Colors.white70,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 2,
                ),
                child: busy
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        mustCheckAgain ? 'PERIKSA ULANG' : 'SIMPAN',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2.0,
                        ),
                      ),
              ),
            ),
            SizedBox(height: compact ? 4 : 8),
            TextButton(
              key: const Key('child_skip_button'),
              onPressed: busy ? null : onNantiSaja,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(fromGate ? 'Nanti saja' : 'Batal'),
            ),
          ],
        ),
      ),
    );
  }
}
