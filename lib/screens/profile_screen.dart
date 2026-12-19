import 'package:flutter/material.dart';
import '../services/active_child_store.dart';
import '../services/supabase_service.dart';
import '../services/profile_service.dart';
import '../services/auth_error_message.dart';
import '../services/auth_service.dart';
import 'akun_saya_screen.dart';
import 'edit_profil_screen.dart';
import 'kontak_pendamping_screen.dart';
import 'keamanan_akun_screen.dart';
import 'pilih_anak_screen.dart';
import 'privacy_policy_screen.dart';
import 'tentang_inkusense_screen.dart';
import 'credits_screen.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onNavigateHome;
  final ValueChanged<int>? onNavigate;
  const ProfileScreen({super.key, this.onNavigateHome, this.onNavigate});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileService _profileService = ProfileService();
  final AuthService _authService = AuthService();
  bool _isLoggingOut = false;

  // Data dinamis
  String _bergabungSejak = '-';
  String _lastSignIn = '-';
  String? _activeChildName;

  @override
  void initState() {
    super.initState();
    _loadActivityData();
    _loadActiveChild();
  }

  /// Anak aktif dibaca dari perangkat (per akun), jadi tetap tampil offline.
  Future<void> _loadActiveChild() async {
    final user = SupabaseService().currentUser;
    final child = (user == null || user.isAnonymous)
        ? null
        : await const ActiveChildStore().get(user.id);
    if (mounted) setState(() => _activeChildName = child?.displayName);
  }

  Future<void> _openChildProfiles() async {
    final user = SupabaseService().currentUser;
    if (user == null || user.isAnonymous) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Profil anak hanya untuk akun terdaftar. '
            'Mode tamu tidak menyimpan profil anak.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const PilihAnakScreen()));
    await _loadActiveChild();
  }

  void _loadActivityData() {
    _bergabungSejak = _profileService.getBergabungSejak();
    _lastSignIn = _profileService.getLastSignIn();
    if (mounted) setState(() {});
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Keluar Akun'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar',
                style: TextStyle(color: Color(0xFFE53935))),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isLoggingOut = true);
    try {
      // Navigasi ke layar login ditangani listener sesi di main.dart.
      await _authService.signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal logout. ${authErrorMessage(e)}'),
          backgroundColor: const Color(0xFFE53935),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ));
      }
    }
    if (mounted) setState(() => _isLoggingOut = false);
  }

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final hp = sw < 360 ? 16.0 : 24.0;
    final isAnonymous =
        SupabaseService().currentUser?.isAnonymous ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: const Text('Profil',
            style: TextStyle(
                color: Color(0xFF333333),
                fontSize: 22,
                fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ============================
            // SECTION 1: AKUN SAYA
            // ============================
            _sectionTitle('Akun Saya'),
            const SizedBox(height: 12),
            _card([
              _menuItem(
                icon: Icons.person_outline,
                title: 'Informasi Pribadi',
                subtitle: 'Lihat data diri Anda',
                onTap: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const InformasiPribadiScreen()));
                  _loadActivityData(); // refresh data saat kembali
                },
              ),
              _divider(),
              if (isAnonymous)
                _menuItem(
                  icon: Icons.app_registration,
                  title: 'Daftar Akun Permanen',
                  subtitle: 'Simpan data dengan akun',
                  iconColor: Colors.orange,
                  textColor: Colors.orange,
                  onTap: _logout,
                )
              else
                _menuItem(
                  icon: Icons.edit_outlined,
                  title: 'Edit Profil',
                  subtitle: 'Ubah foto dan data diri',
                  onTap: () async {
                    final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const EditProfilScreen()));
                    if (changed == true) _loadActivityData();
                  },
                ),
            ]),
            const SizedBox(height: 28),

            // ============================
            // SECTION: PROFIL ANAK
            // ============================
            _sectionTitle('Profil Anak'),
            const SizedBox(height: 12),
            _card([
              _menuItem(
                key: const ValueKey('profile_child_menu'),
                icon: Icons.child_care_outlined,
                title: isAnonymous
                    ? 'Profil Anak'
                    : (_activeChildName == null
                        ? 'Belum ada anak aktif'
                        : 'Anak aktif: $_activeChildName'),
                subtitle: isAnonymous
                    ? 'Tidak tersedia dalam mode tamu'
                    : 'Ganti atau tambah profil anak',
                onTap: _openChildProfiles,
              ),
            ]),
            const SizedBox(height: 28),

            // ============================
            // SECTION 2: KONTAK PENDAMPING
            // ============================
            _sectionTitle('Kontak Pendamping'),
            const SizedBox(height: 12),
            _card([
              _menuItem(
                icon: Icons.contact_phone_outlined,
                title: 'Kelola Kontak Pendamping',
                subtitle: 'Tambah, ubah, atau hapus kontak',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const KontakPendampingScreen())),
              ),
            ]),
            const SizedBox(height: 28),

            // ============================
            // SECTION 3: KEAMANAN AKUN & PRIVASI
            // ============================
            _sectionTitle('Keamanan Akun & Privasi'),
            const SizedBox(height: 12),
            _card([
              if (!isAnonymous) ...[
                _menuItem(
                  icon: Icons.shield_outlined,
                  title: 'Pengaturan Keamanan',
                  subtitle: 'Password, email & keamanan akun',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const KeamananAkunScreen())),
                ),
                _divider(),
              ],
              _menuItem(
                icon: Icons.privacy_tip_outlined,
                title: 'Privasi & Kebijakan',
                subtitle: 'Syarat dan ketentuan InkuSense',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen())),
              ),
              _divider(),
              _menuItem(
                icon: Icons.info_outline,
                title: 'Tentang InkuSense',
                subtitle: 'Informasi aplikasi dan pengembang',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TentangInkusenseScreen())),
              ),
              _divider(),
              _menuItem(
                icon: Icons.verified_user_outlined,
                title: 'Kredit & Lisensi',
                subtitle: 'Daftar lisensi pihak ketiga (Pixabay, dll)',
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const CreditsScreen())),
              ),
            ]),
            const SizedBox(height: 28),

            // ============================
            // SECTION 4: AKTIVITAS AKUN (read-only)
            // ============================
            _sectionTitle('Aktivitas Akun'),
            const SizedBox(height: 12),
            _card([
              _menuItem(
                icon: Icons.calendar_today_outlined,
                title: 'Bergabung Sejak',
                subtitle: _bergabungSejak,
                showArrow: false,
              ),
              _divider(),
              _menuItem(
                icon: Icons.phone_android_outlined,
                title: 'Login Terakhir',
                subtitle: _lastSignIn,
                showArrow: false,
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.circle, color: Color(0xFF4CAF50), size: 8),
                    SizedBox(width: 6),
                    Text('Akun Aktif',
                        style: TextStyle(
                            color: Color(0xFF4CAF50),
                            fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 28),

            // ============================
            // TOMBOL LOGOUT
            // ============================
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoggingOut ? null : _logout,
                icon: _isLoggingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Color(0xFFE53935), strokeWidth: 2))
                    : const Icon(Icons.logout_rounded,
                        color: Color(0xFFE53935)),
                label: const Text('Keluar Akun',
                    style: TextStyle(
                        color: Color(0xFFE53935),
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFEBEE),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),

      // BOTTOM NAVIGATION BAR
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF2B2B36),
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          child: BottomNavigationBar(
            backgroundColor: Colors.transparent,
            type: BottomNavigationBarType.fixed,
            showSelectedLabels: true,
            showUnselectedLabels: true,
            selectedItemColor: Colors.white,
            unselectedItemColor: Colors.grey,
            selectedLabelStyle: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.bold, height: 1.5),
            unselectedLabelStyle: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.normal, height: 1.5),
            elevation: 0,
            currentIndex: 3,
            onTap: (index) {
              if (widget.onNavigate != null) {
                widget.onNavigate!(index);
              } else if (index == 0 && widget.onNavigateHome != null) {
                widget.onNavigateHome!();
              }
            },
            items: [
              _navItem(Icons.home_outlined, 'Beranda', false),
              _navItem(Icons.bar_chart_outlined, 'Riwayat', false),
              _navItem(Icons.help_outline, 'BantuanKu', false),
              _navItem(Icons.person_outline, 'Profil', true),
            ],
          ),
        ),
      ),
    );
  }

  // ========== Helper Widgets ==========

  Widget _sectionTitle(String title) => Text(title,
      style: const TextStyle(
          fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF333333)));

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(children: children),
      );

  Widget _divider() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Divider(color: Colors.grey.withOpacity(0.15), height: 1));

  Widget _menuItem({
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    bool showArrow = true,
    Widget? trailing,
    VoidCallback? onTap,
    Color? iconColor,
    Color? textColor,
  }) {
    final sw = MediaQuery.of(context).size.width;
    return ListTile(
      key: key,
      contentPadding:
          EdgeInsets.symmetric(horizontal: sw < 360 ? 16 : 24, vertical: 8),
      leading: Container(
        padding: EdgeInsets.all(sw < 360 ? 8 : 10),
        decoration: BoxDecoration(
            color: iconColor != null
                ? iconColor.withOpacity(0.1)
                : const Color(0xFFF0F5FF),
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon,
            color: iconColor ?? const Color(0xFF2C74E3),
            size: sw < 360 ? 20 : 24),
      ),
      title: Text(title,
          style: TextStyle(
              fontSize: sw < 360 ? 13 : 15,
              fontWeight: FontWeight.bold,
              color: textColor ?? const Color(0xFF333333)),
          overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(subtitle,
            style: TextStyle(
                fontSize: sw < 360 ? 10 : 12,
                color: textColor?.withOpacity(0.7) ?? Colors.grey),
            overflow: TextOverflow.ellipsis),
      ),
      trailing: trailing ??
          (showArrow
              ? const Icon(Icons.arrow_forward_ios,
                  size: 16, color: Colors.grey)
              : null),
      onTap: onTap,
    );
  }

  BottomNavigationBarItem _navItem(IconData icon, String label, bool active) =>
      BottomNavigationBarItem(
        icon: Container(
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
              color: active ? const Color(0xFF2C74E3) : Colors.transparent,
              shape: BoxShape.circle),
          child:
              Icon(icon, color: active ? Colors.white : Colors.grey, size: 22),
        ),
        label: label,
      );
}
