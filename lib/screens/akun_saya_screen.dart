import 'package:flutter/material.dart';
import '../services/profile_service.dart';

/// Screen Informasi Pribadi - menampilkan data dari Supabase Auth
/// Data bersifat read-only, untuk edit gunakan EditProfilScreen
class InformasiPribadiScreen extends StatefulWidget {
  const InformasiPribadiScreen({super.key});
  @override
  State<InformasiPribadiScreen> createState() => _InformasiPribadiScreenState();
}

class _InformasiPribadiScreenState extends State<InformasiPribadiScreen> {
  final ProfileService _service = ProfileService();
  bool _isLoading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    final metaData = _service.getUserMetadata();
    final profileData = await _service.getProfile();
    
    _data = {
      ...metaData,
      if (profileData != null) ...profileData,
    };
    
    // Sedikit delay agar loading terasa natural
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() => _isLoading = false);
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      final d = DateTime.parse(raw);
      const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
      return '${d.day} ${months[d.month]} ${d.year}';
    } catch (_) { return '-'; }
  }

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final hp = sw < 360 ? 16.0 : 24.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9), surfaceTintColor: Colors.transparent,
        elevation: 0, centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Informasi Pribadi',
          style: TextStyle(color: Color(0xFF333333), fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF2C74E3)))
        : RefreshIndicator(
            color: const Color(0xFF2C74E3),
            onRefresh: _loadData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: hp, vertical: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Avatar card
                Center(
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF2C74E3), width: 3),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(50),
                        child: Image.asset(_data['avatar_url']?.toString().isNotEmpty == true ? _data['avatar_url'].toString() : 'assets/images/avatar_user.png',
                          width: 100, height: 100, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const CircleAvatar(
                            radius: 50, backgroundColor: Color(0xFFE0E7FF),
                            child: Icon(Icons.person, color: Color(0xFF3B82F6), size: 50))),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(_data['full_name']?.toString().isNotEmpty == true ? _data['full_name'].toString() : 'Pengguna InkuSense',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF333333))),

                  ]),
                ),
                const SizedBox(height: 28),

                // Info card
                Container(
                  padding: EdgeInsets.all(sw < 360 ? 14 : 20),
                  decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: Column(children: [
                    _infoRow(Icons.person_outline, 'Nama Lengkap',
                      _data['full_name']?.toString().isNotEmpty == true ? _data['full_name'].toString() : '-'),
                    _div(),
                    _infoRow(Icons.email_outlined, 'Email',
                      _data['email']?.toString().isNotEmpty == true ? _data['email'].toString() : '-'),
                    _div(),
                    _infoRow(Icons.phone_outlined, 'Nomor Telepon',
                      _data['phone']?.toString().isNotEmpty == true ? _data['phone'].toString() : 'Belum diisi'),
                    _div(),
                    _infoRow(Icons.calendar_today_outlined, 'Bergabung Sejak',
                      _formatDate(_data['created_at']?.toString())),
                  ]),
                ),
                const SizedBox(height: 40),
              ]),
            ),
          ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    final sw = MediaQuery.of(context).size.width;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          padding: EdgeInsets.all(sw < 360 ? 10 : 12),
          decoration: BoxDecoration(color: const Color(0xFFF0F5FF), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: const Color(0xFF2C74E3), size: sw < 360 ? 20 : 24),
        ),
        SizedBox(width: sw < 360 ? 12 : 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: sw < 360 ? 11 : 12, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: sw < 360 ? 13 : 15, fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
            overflow: TextOverflow.ellipsis),
        ])),
      ]),
    );
  }

  Widget _div() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Divider(color: Colors.grey.withOpacity(0.15), height: 24));
}
