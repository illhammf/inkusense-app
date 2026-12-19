import 'package:flutter/material.dart';

class ActionButtonsRow extends StatelessWidget {
  final VoidCallback onBackspace;
  final VoidCallback onSpace;
  final VoidCallback onClearAll;
  /// `null` menonaktifkan tombol simpan (misalnya selama penyimpanan).
  final VoidCallback? onSaveHistory;
  final bool isSaving;

  const ActionButtonsRow({
    super.key,
    required this.onBackspace,
    required this.onSpace,
    required this.onClearAll,
    required this.onSaveHistory,
    this.isSaving = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildButton(
                icon: Icons.backspace_outlined,
                label: 'Hapus\nHuruf',
                bgColor: const Color(0xFFEFF6FF), // soft blue
                textColor: const Color(0xFF3B82F6), // blue
                onTap: onBackspace,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildButton(
                icon: Icons.space_bar,
                label: 'Spasi',
                bgColor: const Color(0xFFEFF6FF), // soft blue
                textColor: const Color(0xFF3B82F6), // blue
                onTap: onSpace,
                singleLine: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildButton(
                icon: Icons.cleaning_services_outlined,
                label: 'Bersihkan\nSemua',
                bgColor: const Color(0xFFEFF6FF), // soft blue
                textColor: const Color(0xFF3B82F6), // blue
                onTap: onClearAll,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          button: true,
          enabled: onSaveHistory != null,
          child: GestureDetector(
            key: const ValueKey('isyarat_save_button'),
            onTap: onSaveHistory,
            child: Container(
              height: 50,
              width: double.infinity,
              decoration: BoxDecoration(
                color: onSaveHistory == null
                    ? const Color(0xFF93B4F0)
                    : const Color(0xFF3B82F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSaving)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(Icons.save_outlined,
                        color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isSaving ? 'Menyimpan…' : 'Simpan ke Histori',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButton({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color textColor,
    required VoidCallback onTap,
    bool singleLine = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: textColor),
            const SizedBox(width: 8),
            Text(
              label,
              textAlign: TextAlign.left,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
