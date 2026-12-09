# Vendored Plugin Notes

- **Original Package**: `hand_landmarker`
- **Original Version**: `2.2.0`
- **Vendored Date**: `2026-07-20`

## Alasan Vendoring (Untuk Metodologi Skripsi)
Plugin `hand_landmarker` versi 2.2.0 dari `pub.dev` tidak mengekspos field `handedness` dari hasil prediksi MediaPipe. Field ini sangat penting untuk klasifikasi bahasa isyarat BISINDO (2 tangan) guna memastikan slot Tangan Kiri (fitur 0-62) dan Tangan Kanan (fitur 63-125) terisi dengan urutan yang 100% tepat, dan tidak terbalik karena rotasi/mirroring kamera.

## Perubahan yang Dibuat
1. **Native (Android)**: Memodifikasi `MyHandLandmarker.kt` untuk membaca `result.handedness()[handIndex][0].categoryName()` dan menambahkannya ke string JSON yang dikembalikan ke JNI.
2. **Dart**: Menambahkan field `final String handedness;` pada kelas `Hand` di `hand_landmarker.dart`. Constructor dimodifikasi menjadi `Hand(this.landmarks, [this.handedness = "Unknown"]);` agar perubahan ini 100% *backward-compatible* dengan kode SIBI yang tidak memakai `handedness`.
