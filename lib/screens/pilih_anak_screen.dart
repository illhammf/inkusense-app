import 'package:flutter/material.dart';

import '../models/child_profile.dart';
import '../services/active_child_store.dart';
import '../services/child_profile_service.dart';
import '../services/supabase_service.dart';
import 'welcome_profile_screen.dart';

/// Memilih, mengganti, atau menambah profil anak.
///
/// Ditutup dengan [ChildProfile] yang dipilih (sudah menjadi anak aktif), atau
/// `null` bila pengguna kembali tanpa memilih.
class PilihAnakScreen extends StatefulWidget {
  /// Daftar yang sudah dimuat (dari gerbang). `null` = dimuat di layar ini.
  final List<ChildProfile>? initialChildren;

  /// Dibuka dari gerbang setelah login.
  final bool fromGate;

  /// Langsung membuka form "Buat profil anak" bila belum ada anak.
  final bool createIfEmpty;

  const PilihAnakScreen({
    super.key,
    this.initialChildren,
    this.fromGate = false,
    this.createIfEmpty = false,
  });

  @override
  State<PilihAnakScreen> createState() => _PilihAnakScreenState();
}

class _PilihAnakScreenState extends State<PilihAnakScreen> {
  final _service = ChildProfileService();
  final _store = const ActiveChildStore();

  List<ChildProfile>? _children;
  ChildProfile? _active;
  String? _error;
  bool _loading = false;
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _children = widget.initialChildren;
    _loadActive();
    if (_children == null) {
      _load();
    } else {
      _maybeOpenCreate();
    }
  }

  Future<void> _loadActive() async {
    final user = SupabaseService().currentUser;
    if (user == null) return;
    final active = await _store.get(user.id);
    if (mounted) setState(() => _active = active);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final children = await _service.listChildren();
      if (!mounted) return;
      setState(() {
        _children = children;
        _loading = false;
      });
      _maybeOpenCreate();
    } on ChildProfileException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _maybeOpenCreate() {
    if (!widget.createIfEmpty || _autoOpened) return;
    if (_children?.isEmpty != true) return;
    _autoOpened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _add();
    });
  }

  Future<void> _select(ChildProfile child) async {
    final user = SupabaseService().currentUser;
    if (user == null) return;
    await _store.set(user.id, child);
    if (mounted) Navigator.of(context).pop(child);
  }

  /// "Nanti saja" dari gerbang: diingat per akun supaya pemilih tidak muncul
  /// setiap aplikasi dibuka.
  Future<void> _skip() async {
    final user = SupabaseService().currentUser;
    if (user != null) await _store.setSetupSkipped(user.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _add() async {
    final created = await Navigator.of(context).push<ChildProfile>(
      MaterialPageRoute(
        builder: (_) => WelcomeProfileScreen(knownChildren: _children),
      ),
    );
    if (created != null && mounted) Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: !widget.fromGate,
        title: const Text(
          'Profil Anak',
          style: TextStyle(
            color: Color(0xFF333333),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading && _children == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2C74E3)),
      );
    }

    final children = _children;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Text(
          widget.fromGate
              ? 'Pilih profil anak yang akan memakai aplikasi ini.'
              : 'Riwayat disimpan untuk profil anak yang aktif.',
          style: const TextStyle(fontSize: 14, color: Color(0xFF555555)),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          _ErrorBox(message: _error!, onRetry: _loading ? null : _load),
          if (_active != null) ...[
            const SizedBox(height: 12),
            Text(
              'Anak aktif tersimpan di perangkat ini: ${_active!.displayName}',
              style: const TextStyle(fontSize: 13, color: Color(0xFF555555)),
            ),
          ],
          const SizedBox(height: 16),
        ],
        if (children != null && children.isEmpty && _error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Belum ada profil anak.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Color(0xFF555555)),
            ),
          ),
        if (children != null)
          for (final child in children) ...[
            _ChildTile(
              child: child,
              active: child.id == _active?.id,
              onTap: () => _select(child),
            ),
            const SizedBox(height: 12),
          ],
        if (children != null) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('add_child_button'),
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: Text(children.isEmpty ? 'Buat profil anak' : 'Tambah anak'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: const Color(0xFF2C74E3),
              side: const BorderSide(color: Color(0xFF2C74E3), width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
        if (widget.fromGate) ...[
          const SizedBox(height: 8),
          TextButton(
            key: const Key('picker_skip_button'),
            onPressed: _skip,
            child: const Text('Nanti saja'),
          ),
        ],
      ],
    );
  }
}

class _ChildTile extends StatelessWidget {
  final ChildProfile child;
  final bool active;
  final VoidCallback onTap;

  const _ChildTile({
    required this.child,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? const Color(0xFF2C74E3) : Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFF0F5FF),
                child: Icon(Icons.child_care, color: Color(0xFF2C74E3)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  child.displayName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
              ),
              if (active)
                const Text(
                  'Aktif',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C74E3),
                  ),
                )
              else
                const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: const TextStyle(color: Color(0xFFC62828))),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
