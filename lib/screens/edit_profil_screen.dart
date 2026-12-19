import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_error_message.dart';
import '../services/profile_service.dart';

class EditProfilScreen extends StatefulWidget {
  const EditProfilScreen({super.key});
  @override
  State<EditProfilScreen> createState() => _EditProfilScreenState();
}

class _EditProfilScreenState extends State<EditProfilScreen> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _namaCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _isSaving = false;

  final String _avaMale = 'assets/images/avatar_cowok.png';
  final String _avaFemale = 'assets/images/avatar_cewek.png';
  String? _selectedAvatar;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final meta = _profileService.getUserMetadata();
    final profile = await _profileService.getProfile();
    
    final data = {
      ...meta,
      if (profile != null) ...profile,
    };
    
    if (mounted) {
      setState(() {
        _namaCtrl.text = data['full_name']?.toString() ?? '';
        _phoneCtrl.text = data['phone']?.toString() ?? '';

        final currentAvatar = data['avatar_url']?.toString();
        if (currentAvatar == _avaMale || currentAvatar == _avaFemale) {
          _selectedAvatar = currentAvatar;
        }
      });
    }
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await _profileService.updateProfile(
        fullName: _namaCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        avatarUrl: _selectedAvatar,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 12),
              Text('Profil berhasil diperbarui!'),
            ]),
            backgroundColor: const Color(0xFF4CAF50),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is ProfileUpdateException
                ? e.message
                : 'Gagal menyimpan. ${authErrorMessage(e)}'),
            backgroundColor: const Color(0xFFE53935),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final hp = sw < 360 ? 16.0 : 24.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Edit Profil',
          style: TextStyle(color: Color(0xFF333333), fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: hp, vertical: 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar
              const Center(
                child: Text(
                  'Pilih Avatar Anda',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF555555)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAvatarOption(_avaMale, 'Laki-laki'),
                  _buildAvatarOption(_avaFemale, 'Perempuan'),
                ],
              ),
              const SizedBox(height: 32),

              const Text('Nama Lengkap', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
              const SizedBox(height: 8),
              _field(_namaCtrl, 'Masukkan nama lengkap', Icons.person_outline,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama tidak boleh kosong' : null,
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]'))]),
              const SizedBox(height: 24),

              const Text('Nomor Telepon', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
              const SizedBox(height: 8),
              _field(_phoneCtrl, 'Masukkan nomor telepon', Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                formatters: [FilteringTextInputFormatter.digitsOnly]),
              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity, height: 56,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C74E3),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF2C74E3).withOpacity(0.5),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isSaving
                    ? const SizedBox(width: 24, height: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : const Text('Simpan Perubahan',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String hint, IconData icon, {
    TextInputType? keyboardType, String? Function(String?)? validator,
    List<TextInputFormatter>? formatters,
  }) {
    return TextFormField(
      controller: ctrl, keyboardType: keyboardType, validator: validator,
      inputFormatters: formatters,
      style: const TextStyle(fontSize: 15, color: Color(0xFF333333)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        prefixIcon: Icon(icon, color: const Color(0xFF2C74E3), size: 22),
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF2C74E3), width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE53935))),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildAvatarOption(String assetPath, String label) {
    final isSelected = _selectedAvatar == assetPath;
    
    return GestureDetector(
      onTap: () => setState(() => _selectedAvatar = assetPath),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? const Color(0xFF2C74E3) : Colors.transparent,
                width: 3,
              ),
            ),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: Colors.grey[200],
              backgroundImage: AssetImage(assetPath),
              onBackgroundImageError: (_, __) {},
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? const Color(0xFF2C74E3) : const Color(0xFF555555),
            ),
          ),
        ],
      ),
    );
  }
}
