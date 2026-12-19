import 'package:flutter/material.dart';

import '../screens/pilih_anak_screen.dart';
import '../services/riwayat_service.dart';

/// Menampilkan hasil simpan riwayat. Pesan sukses hanya bila data benar-benar
/// tersimpan; tanpa anak aktif, pesan disertai tombol "Buat profil anak".
void showRiwayatSaveResult(BuildContext context, SaveResult result) {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final needsChild = result.status == SaveStatus.noActiveChild;

  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(result.message),
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: result.isSaved ? 3 : 6),
      backgroundColor: result.isSaved
          ? const Color(0xFF2E7D32)
          : (needsChild ? const Color(0xFFE65100) : const Color(0xFFC62828)),
      action: needsChild
          ? SnackBarAction(
              label: 'Buat profil anak',
              textColor: Colors.white,
              onPressed: () => navigator.push(
                MaterialPageRoute(
                  builder: (_) => const PilihAnakScreen(createIfEmpty: true),
                ),
              ),
            )
          : null,
    ),
  );
}
