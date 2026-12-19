import 'package:flutter/material.dart';
import '../models/riwayat_model.dart';
import '../services/riwayat_service.dart';
import 'pilih_anak_screen.dart';

class RiwayatScreen extends StatefulWidget {
  final VoidCallback? onNavigateHome;
  final ValueChanged<int>? onNavigate;
  const RiwayatScreen({super.key, this.onNavigateHome, this.onNavigate});
  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  final RiwayatService _service = RiwayatService();
  RiwayatLoadResult? _result;
  List<RiwayatModel> _allData = [];
  List<RiwayatModel> _filtered = [];
  bool _isLoading = true;
  String _selectedFilter = 'Semua';

  static const _filters = [
    'Semua', 'EkspresiKu', 'CaptionKu', 'IsyaratKu', 'IngatKu', 'SimbolKu',
  ];

  static const _fiturImages = <String, String>{
    'EkspresiKu': 'assets/images/icon_ekspresi.png',
    'CaptionKu': 'assets/images/icon_caption.png',
    'IsyaratKu': 'assets/images/icon_isyarat.png',
    'IngatKu': 'assets/images/icon_ingat.png',
    'SimbolKu': 'assets/images/icon_simbol.png',
  };

  static const _fiturColors = <String, Color>{
    'EkspresiKu': Color(0xFFFF9800),
    'CaptionKu': Color(0xFF4CAF50),
    'IsyaratKu': Color(0xFF2196F3),
    'IngatKu': Color(0xFF9C27B0),
    'SimbolKu': Color(0xFFE91E63),
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final result = await _service.loadRiwayat();
    if (!mounted) return;
    setState(() {
      _result = result;
      _allData = List.of(result.items);
      _applyFilter();
      _isLoading = false;
    });
  }

  void _applyFilter() {
    if (_selectedFilter == 'Semua') {
      _filtered = List.from(_allData);
    } else {
      _filtered = _allData.where((r) => r.fitur == _selectedFilter).toList();
    }
  }

  void _onFilterChanged(String filter) {
    setState(() {
      _selectedFilter = filter;
      _applyFilter();
    });
  }

  Future<void> _deleteRiwayat(RiwayatModel item) async {
    // Hapus dari tampilan dulu; dikembalikan bila server tidak menghapus.
    setState(() {
      _allData.removeWhere((element) => element.id == item.id);
      _filtered.removeWhere((element) => element.id == item.id);
    });

    try {
      await _service.deleteRiwayat(item);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Riwayat berhasil dihapus')),
        );
      }
    } on RiwayatException catch (e) {
      if (!mounted) return;
      setState(() {
        _allData
          ..add(item)
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
        _applyFilter();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _openChildProfiles() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PilihAnakScreen(createIfEmpty: true),
      ),
    );
    if (mounted) _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0, centerTitle: true,
        automaticallyImplyLeading: false,
        title: const Text('Riwayat',
          style: TextStyle(color: Color(0xFF333333), fontSize: 22, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Filter chips
          _buildFilterChips(),
          const SizedBox(height: 8),
          // Content
          Expanded(child: _buildContent()),
        ],
      ),

      // BOTTOM NAVIGATION BAR
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF2B2B36),
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          child: BottomNavigationBar(
            backgroundColor: Colors.transparent,
            type: BottomNavigationBarType.fixed,
            showSelectedLabels: true, showUnselectedLabels: true,
            selectedItemColor: Colors.white, unselectedItemColor: Colors.grey,
            selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, height: 1.5),
            unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal, height: 1.5),
            elevation: 0, currentIndex: 1,
            onTap: (index) {
              if (widget.onNavigate != null) {
                widget.onNavigate!(index);
              } else if (index == 0 && widget.onNavigateHome != null) {
                widget.onNavigateHome!();
              }
            },
            items: [
              _navItem(Icons.home_outlined, 'Beranda', false),
              _navItem(Icons.bar_chart_outlined, 'Riwayat', true),
              _navItem(Icons.help_outline, 'BantuanKu', false),
              _navItem(Icons.person_outline, 'Profil', false),
            ],
          ),
        ),
      ),
    );
  }

  BottomNavigationBarItem _navItem(IconData icon, String label, bool active) =>
    BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(8), margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(color: active ? const Color(0xFF2C74E3) : Colors.transparent, shape: BoxShape.circle),
        child: Icon(icon, color: active ? Colors.white : Colors.grey, size: 22),
      ),
      label: label,
    );

  // ==========================================
  // FILTER CHIPS
  // ==========================================
  Widget _buildFilterChips() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _filters[i];
          final active = _selectedFilter == f;
          return GestureDetector(
            onTap: () => _onFilterChanged(f),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: active ? const Color(0xFF2C74E3) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? const Color(0xFF2C74E3) : Colors.grey.shade300,
                  width: 1.5,
                ),
                boxShadow: active ? [
                  BoxShadow(color: const Color(0xFF2C74E3).withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
                ] : null,
              ),
              child: Center(
                child: Text(f, style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600,
                  color: active ? Colors.white : const Color(0xFF555555),
                )),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // CONTENT
  // ==========================================
  Widget _buildContent() {
    final result = _result;
    if (_isLoading || result == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF2C74E3)));
    }
    switch (result.status) {
      case RiwayatLoadStatus.failed:
        return _buildMessage(
          key: const ValueKey('riwayat_error'),
          icon: Icons.cloud_off_outlined,
          title: 'Gagal memuat riwayat',
          body: result.message ?? 'Coba lagi beberapa saat lagi.',
          actionLabel: 'Coba lagi',
          onAction: _loadData,
        );
      case RiwayatLoadStatus.guest:
        return _buildMessage(
          key: const ValueKey('riwayat_guest'),
          icon: Icons.person_outline,
          title: 'Mode tamu',
          body: 'Mode tamu tidak menyimpan riwayat. Masuk dengan akun '
              'terdaftar untuk menyimpan riwayat anak.',
        );
      case RiwayatLoadStatus.noActiveChild:
        return _buildMessage(
          key: const ValueKey('riwayat_no_child'),
          icon: Icons.child_care_outlined,
          title: 'Belum ada profil anak aktif',
          body: 'Riwayat disimpan per anak. Pilih atau buat profil anak '
              'terlebih dahulu.',
          actionLabel: 'Pilih / buat profil anak',
          onAction: _openChildProfiles,
        );
      case RiwayatLoadStatus.backendUnavailable:
        return _buildMessage(
          key: const ValueKey('riwayat_unavailable'),
          icon: Icons.cloud_off_outlined,
          title: 'Riwayat tidak tersedia',
          body: 'Aplikasi belum terhubung ke server.',
        );
      case RiwayatLoadStatus.notSignedIn:
        return _buildMessage(
          key: const ValueKey('riwayat_signed_out'),
          icon: Icons.lock_outline,
          title: 'Belum masuk',
          body: 'Masuk dengan akun terdaftar untuk melihat riwayat.',
        );
      case RiwayatLoadStatus.ok:
        break;
    }

    return RefreshIndicator(
      color: const Color(0xFF2C74E3),
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (result.child != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Riwayat ${result.child!.displayName}',
                key: const ValueKey('riwayat_child_name'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF555555)),
              ),
            ),
          if (result.truncated) _buildTruncatedBanner(),
          if (_filtered.isEmpty)
            _buildEmptyState()
          else
            for (var i = 0; i < _filtered.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _buildCard(_filtered[i]),
            ],
        ],
      ),
    );
  }

  Widget _buildTruncatedBanner() {
    return Container(
      key: const ValueKey('riwayat_truncated_banner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(children: [
        Icon(Icons.info_outline, size: 18, color: Color(0xFF2C74E3)),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Menampilkan riwayat terbaru',
            style: TextStyle(fontSize: 13, color: Color(0xFF2C74E3), fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }

  Widget _buildMessage({
    required Key key,
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      key: key,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF555555))),
          const SizedBox(height: 8),
          Text(body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.grey, height: 1.5)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C74E3),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(actionLabel),
            ),
          ],
        ]),
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================
  Widget _buildEmptyState() {
    return Padding(
      key: const ValueKey('riwayat_empty'),
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Color(0xFFF0F5FF),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.history_outlined, size: 64, color: Colors.grey.shade400),
        ),
        const SizedBox(height: 24),
        const Text('Belum ada riwayat aktivitas',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF555555))),
        const SizedBox(height: 8),
        Text(
          _selectedFilter == 'Semua'
            ? 'Mulai gunakan fitur InkuSense\nuntuk melihat riwayat di sini'
            : 'Belum ada riwayat untuk fitur $_selectedFilter',
          style: const TextStyle(fontSize: 13, color: Colors.grey, height: 1.5),
          textAlign: TextAlign.center,
        ),
      ]),
    );
  }

  // ==========================================
  // CARD RIWAYAT
  // ==========================================
  Widget _buildCard(RiwayatModel item) {
    final color = _fiturColors[item.fitur] ?? const Color(0xFF2C74E3);
    final imagePath = _fiturImages[item.fitur] ?? 'assets/images/logo_inkusense.png';

    return Dismissible(
      key: Key('${item.source.table}_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async {
        return await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Riwayat'),
            content: const Text('Apakah Anda yakin ingin menghapus riwayat ini?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Hapus', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        _deleteRiwayat(item);
      },
      child: GestureDetector(
        onTap: () => _showDetail(item),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.grey.withValues(alpha: 0.06), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Image.asset(imagePath, width: 26, height: 26, color: color),
            ),
            const SizedBox(width: 14),
            // Content
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Fitur badge + waktu
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(item.fitur, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                  ),
                  const Spacer(),
                  Text(_formatWaktu(item.occurredAt),
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ]),
                const SizedBox(height: 8),
                // Judul
                Text(item.judul,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF333333)),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
                if (item.deskripsi != null && item.deskripsi!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(item.deskripsi!,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                // Status badge
                if (item.status != null && item.status!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildStatusBadge(item.status!),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          ],
        ),
      ),
    ));
  }

  Widget _buildStatusBadge(String status) {
    final isSelesai = status.toLowerCase() == 'selesai';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isSelesai ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(status,
        style: TextStyle(
          fontSize: 11, fontWeight: FontWeight.w600,
          color: isSelesai ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
        )),
    );
  }

  // ==========================================
  // DETAIL BOTTOM SHEET
  // ==========================================
  void _showDetail(RiwayatModel item) {
    final color = _fiturColors[item.fitur] ?? const Color(0xFF2C74E3);
    final imagePath = _fiturImages[item.fitur] ?? 'assets/images/logo_inkusense.png';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Handle
            Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),

            // Header
            Row(children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                child: Image.asset(imagePath, width: 28, height: 28, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text(item.fitur, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
                ),
                const SizedBox(height: 8),
                Text(item.judul,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF333333))),
              ])),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Hapus Riwayat'),
                      content: const Text('Apakah Anda yakin ingin menghapus riwayat ini?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          child: const Text('Hapus', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    if (!mounted) return;
                    Navigator.of(context).pop(); // close bottom sheet
                    _deleteRiwayat(item);
                  }
                },
              ),
            ]),
            const SizedBox(height: 20),

            // Waktu
            _detailRow(Icons.access_time_outlined, 'Waktu', _formatWaktuLengkap(item.occurredAt)),

            // Status
            if (item.status != null && item.status!.isNotEmpty)
              _detailRow(Icons.flag_outlined, 'Status', item.status!),

            // Deskripsi
            if (item.deskripsi != null && item.deskripsi!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Deskripsi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F9F9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(item.deskripsi!, style: const TextStyle(fontSize: 14, color: Color(0xFF333333), height: 1.5)),
              ),
            ],

            // Detail spesifik fitur
            if (item.detail != null && item.detail!.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('Detail', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF555555))),
              const SizedBox(height: 8),
              _buildDetailSection(item),
            ],

            const SizedBox(height: 24),
          ]),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 12),
        Text('$label: ', style: const TextStyle(fontSize: 13, color: Colors.grey)),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF333333)))),
      ]),
    );
  }

  Widget _buildDetailSection(RiwayatModel item) {
    final detail = item.detail!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: detail.entries.map((e) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 120,
                child: Text(_formatKey(e.key),
                  style: const TextStyle(fontSize: 13, color: Colors.grey)),
              ),
              Expanded(
                child: Text('${e.value}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF333333))),
              ),
            ]),
          );
        }).toList(),
      ),
    );
  }

  // ==========================================
  // HELPERS
  // ==========================================
  String _formatKey(String key) {
    // snake_case to Title Case
    return key.split('_').map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  }

  String _formatWaktu(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _formatWaktuLengkap(DateTime dt) {
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final jam = dt.hour.toString().padLeft(2, '0');
    final menit = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month]} ${dt.year}, $jam:$menit';
  }
}
