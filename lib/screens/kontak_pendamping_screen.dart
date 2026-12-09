import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/kontak_pendamping_model.dart';
import '../services/profile_service.dart';

class KontakPendampingScreen extends StatefulWidget {
  const KontakPendampingScreen({super.key});
  @override
  State<KontakPendampingScreen> createState() => _KontakPendampingScreenState();
}

class _KontakPendampingScreenState extends State<KontakPendampingScreen> {
  final ProfileService _service = ProfileService();
  List<KontakPendampingModel> _kontakList = [];
  bool _isLoading = true;
  String? _error;

  static const _hubunganOptions = ['Orang Tua', 'Wali', 'Guru', 'Saudara', 'Lainnya'];

  @override
  void initState() {
    super.initState();
    _loadKontak();
  }

  Future<void> _loadKontak() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      _kontakList = await _service.getKontakPendamping();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _showAddEditDialog({KontakPendampingModel? existing}) {
    final namaCtrl = TextEditingController(text: existing?.nama ?? '');
    final teleponCtrl = TextEditingController(text: existing?.nomorTelepon ?? '');
    String hubungan = existing?.hubungan ?? _hubunganOptions.first;
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            padding: EdgeInsets.only(
              left: 24, right: 24, top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Center(
                    child: Container(width: 40, height: 4,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                  ),
                  const SizedBox(height: 20),
                  Text(existing != null ? 'Edit Kontak Pendamping' : 'Tambah Kontak Pendamping',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF333333))),
                  const SizedBox(height: 24),

                  // Nama
                  const Text('Nama Pendamping', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: namaCtrl,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama tidak boleh kosong' : null,
                    decoration: _inputDecor('Masukkan nama', Icons.person_outline),
                  ),
                  const SizedBox(height: 16),

                  // Telepon
                  const Text('Nomor Telepon', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: teleponCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nomor telepon tidak boleh kosong' : null,
                    decoration: _inputDecor('Masukkan nomor telepon', Icons.phone_outlined),
                  ),
                  const SizedBox(height: 16),

                  // Hubungan
                  const Text('Hubungan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: hubungan,
                    items: _hubunganOptions.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                    onChanged: (v) { if (v != null) setSheetState(() => hubungan = v); },
                    decoration: _inputDecor(null, Icons.group_outlined),
                  ),
                  const SizedBox(height: 28),

                  SizedBox(
                    width: double.infinity, height: 52,
                    child: ElevatedButton(
                      onPressed: saving ? null : () async {
                        if (!formKey.currentState!.validate()) return;
                        setSheetState(() => saving = true);
                        try {
                          if (existing != null) {
                            await _service.updateKontakPendamping(
                              id: existing.id!, nama: namaCtrl.text.trim(),
                              nomorTelepon: teleponCtrl.text.trim(), hubungan: hubungan);
                          } else {
                            await _service.addKontakPendamping(
                              nama: namaCtrl.text.trim(),
                              nomorTelepon: teleponCtrl.text.trim(), hubungan: hubungan);
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadKontak();
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                              content: Text('Error: $e'), backgroundColor: const Color(0xFFE53935),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              margin: const EdgeInsets.all(16)));
                          }
                        }
                        setSheetState(() => saving = false);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C74E3), foregroundColor: Colors.white,
                        elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: saving
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                        : Text(existing != null ? 'Simpan' : 'Tambah',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _inputDecor(String? hint, IconData icon) {
    return InputDecoration(
      hintText: hint, hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF2C74E3), size: 22),
      filled: true, fillColor: const Color(0xFFF9F9F9),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade200)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade200)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2C74E3), width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Future<void> _deleteKontak(KontakPendampingModel kontak) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Kontak'),
        content: Text('Yakin ingin menghapus kontak "${kontak.nama}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Color(0xFFE53935))),
          ),
        ],
      ),
    );
    if (confirm == true && kontak.id != null) {
      try {
        await _service.deleteKontakPendamping(kontak.id!);
        _loadKontak();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent, elevation: 0, centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context)),
        title: const Text('Kontak Pendamping',
          style: TextStyle(color: Color(0xFF333333), fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditDialog(),
        backgroundColor: const Color(0xFF2C74E3),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah', style: TextStyle(fontWeight: FontWeight.bold)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF2C74E3)));
    }
    if (_error != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 56, color: Color(0xFFE53935)),
          const SizedBox(height: 16),
          const Text('Gagal memuat data', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.grey, fontSize: 13), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: _loadKontak, child: const Text('Coba Lagi')),
        ]),
      ));
    }
    if (_kontakList.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.contact_phone_outlined, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text('Belum ada kontak pendamping', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF555555))),
          const SizedBox(height: 8),
          const Text('Tambahkan kontak orang tua, wali,\natau guru pendamping Anda',
            style: TextStyle(color: Colors.grey, fontSize: 13), textAlign: TextAlign.center),
        ]),
      ));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
      itemCount: _kontakList.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final k = _kontakList[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF0F5FF), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.person, color: Color(0xFF2C74E3), size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.nama, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF333333))),
              const SizedBox(height: 4),
              Text(k.nomorTelepon, style: const TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(8)),
                child: Text(k.hubungan, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF2C74E3))),
              ),
            ])),
            PopupMenuButton<String>(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onSelected: (v) {
                if (v == 'edit') _showAddEditDialog(existing: k);
                if (v == 'delete') _deleteKontak(k);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Row(children: [
                  Icon(Icons.edit, size: 18, color: Color(0xFF2C74E3)), SizedBox(width: 8), Text('Edit')])),
                const PopupMenuItem(value: 'delete', child: Row(children: [
                  Icon(Icons.delete, size: 18, color: Color(0xFFE53935)), SizedBox(width: 8),
                  Text('Hapus', style: TextStyle(color: Color(0xFFE53935)))])),
              ],
            ),
          ]),
        );
      },
    );
  }
}
