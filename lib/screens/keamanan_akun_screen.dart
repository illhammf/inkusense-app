import 'package:flutter/material.dart';
import '../services/profile_service.dart';
import '../services/auth_error_message.dart';
import '../utils/auth_validators.dart';

class KeamananAkunScreen extends StatefulWidget {
  const KeamananAkunScreen({super.key});
  @override
  State<KeamananAkunScreen> createState() => _KeamananAkunScreenState();
}

class _KeamananAkunScreenState extends State<KeamananAkunScreen> {
  final ProfileService _profileService = ProfileService();
  bool _isProcessing = false;

  void _showChangePasswordDialog() {

    final newPwCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Container(
          padding: EdgeInsets.only(left: 24, right: 24, top: 24, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          child: Form(key: formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            const Text('Ubah Password', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF333333))),
            const SizedBox(height: 24),
            TextFormField(controller: newPwCtrl, obscureText: true,
              validator: validateNewPassword,
              decoration: _inputDecor('Password Baru', Icons.lock_outline)),
            const SizedBox(height: 16),
            TextFormField(controller: confirmCtrl, obscureText: true,
              validator: (v) { if (v != newPwCtrl.text) return 'Password tidak cocok'; return null; },
              decoration: _inputDecor('Konfirmasi Password', Icons.lock_outline)),
            const SizedBox(height: 28),
            SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
              onPressed: saving ? null : () async {
                if (!formKey.currentState!.validate()) return;
                set(() => saving = true);
                try {
                  await _profileService.updatePassword(newPwCtrl.text.trim());
                  if (ctx.mounted) { Navigator.pop(ctx); _showSuccess('Password berhasil diubah!'); }
                } catch (e) { _showError('Gagal mengubah password. ${authErrorMessage(e)}'); }
                set(() => saving = false);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C74E3), foregroundColor: Colors.white,
                elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                : const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            )),
          ]))),
        ),
      ),
    );
  }


  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Hapus Akun', style: TextStyle(color: Color(0xFFE53935))),
      content: const Text('Tindakan ini tidak dapat dibatalkan. Semua data akan dihapus permanen. Yakin ingin melanjutkan?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus Akun', style: TextStyle(color: Color(0xFFE53935)))),
      ],
    ));
    if (confirm == true) {
      setState(() => _isProcessing = true);
      // Diambil lebih dulu: bila sesi berakhir, listener di main.dart pindah ke
      // layar login dan layar ini sudah tidak ada saat error perlu ditampilkan.
      final messenger = ScaffoldMessenger.of(context);
      try {
        await _profileService.deleteAccount();
      } catch (e) {
        messenger.showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFE53935),
          behavior: SnackBarBehavior.floating,
        ));
      }
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Row(children: [
      const Icon(Icons.check_circle, color: Colors.white, size: 20), const SizedBox(width: 12), Expanded(child: Text(msg))]),
      backgroundColor: const Color(0xFF4CAF50), behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), margin: const EdgeInsets.all(16)));
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg),
      backgroundColor: const Color(0xFFE53935), behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), margin: const EdgeInsets.all(16)));
  }

  InputDecoration _inputDecor(String hint, IconData icon) => InputDecoration(
    hintText: hint, hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
    prefixIcon: Icon(icon, color: const Color(0xFF2C74E3), size: 22),
    filled: true, fillColor: const Color(0xFFF9F9F9),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade200)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade200)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2C74E3), width: 2)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9), surfaceTintColor: Colors.transparent,
        elevation: 0, centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context)),
        title: const Text('Keamanan Akun', style: TextStyle(color: Color(0xFF333333), fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      body: _isProcessing
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF2C74E3)))
        : SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4))]),
            child: Column(children: [
              _item(Icons.lock_outline, 'Ubah Password', 'Ganti password akun Anda', Colors.black87, onTap: _showChangePasswordDialog),
              _divider(),
              _item(Icons.delete_outline, 'Hapus Akun', 'Hapus akun dan semua data Anda',
                const Color(0xFFE53935), iconColor: const Color(0xFFE53935), onTap: _deleteAccount),
            ]),
          ),
        ),
    );
  }

  Widget _item(IconData icon, String title, String sub, Color textColor, {Color? iconColor, VoidCallback? onTap}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: Container(padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: iconColor != null ? iconColor.withOpacity(0.1) : const Color(0xFFF0F5FF),
          borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: iconColor ?? const Color(0xFF2C74E3), size: 24)),
      title: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor)),
      subtitle: Padding(padding: const EdgeInsets.only(top: 4),
        child: Text(sub, style: const TextStyle(fontSize: 12, color: Colors.grey))),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
      onTap: onTap,
    );
  }

  Widget _divider() => Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Divider(color: Colors.grey.withOpacity(0.15), height: 1));
}
