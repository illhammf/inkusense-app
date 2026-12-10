# InkuSense — Development Log

## 2026-12-10 — Tahap 00: Audit & dokumentasi

### Aktivitas
Audit statis read-only terhadap arsitektur Flutter, integrasi Supabase, database, fitur, keamanan, dan konfigurasi Android.

### File diperiksa
- Dibaca penuh: `main.dart`, `constants/app_constants.dart`, seluruh `services/` dan `models/` utama, layer data/domain/provider IngatKu, provider dan sebagian besar service IsyaratKu, `pubspec.yaml`, `.gitignore`, konfigurasi Gradle, manifest, `proguard-rules.pro`, `CLAUDE.md`.
- Dibaca bagian logika atau lewat pencarian: file di `screens/`, `pages/`, `widgets/`, UI IngatKu/IsyaratKu, `gesture_recognition_service.dart`.
- Tidak diaudit: isi model ML, internal plugin `hand_landmarker` (hanya catatan vendoring), folder iOS/web/desktop.

### File diubah
Hanya membuat lima file di `docs/`. Source code, dependency, dan konfigurasi tidak diubah.

### Pengujian

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze --no-pub` (Flutter 3.47.5) | 57 temuan, semuanya `info` (`deprecated_member_use`); 0 error, 0 warning. Exit code 1 karena ada temuan |
| `flutter pub outdated --no-dev-dependencies` | Banyak versi mayor lebih baru; tidak ada yang diubah |
| `flutter test` | Tidak dijalankan: tidak ada test |
| Build APK | Tidak dijalankan. APK debug lama ada di `build/` (bukan hasil audit ini) |
| Menjalankan di perangkat/emulator | Tidak dilakukan |
| Koneksi Supabase | Tidak dapat diuji: tidak ada kredensial |
| Pemindaian pola secret di riwayat Git | Tidak ada kecocokan |

### Temuan utama
- C-01: `.env` tidak terdaftar sebagai asset, jadi konfigurasi backend tidak akan termuat.
- C-02: password tersimpan sebagai teks biasa.
- H-01: tidak ada skema database/RLS di repository.
- H-02 – H-05: bug riwayat, alarm, dan hapus akun.
- Detail di `KNOWN_ISSUES.md`.

### Kendala
- Tidak ada akses dashboard Supabase.
- Git menolak repository ("dubious ownership") karena pemilik berbeda dari user shell; diatasi dengan `git -c safe.directory=…` per perintah, tanpa mengubah konfigurasi.

### Pekerjaan berikutnya
**Tahap 01 — perbaiki C-01.** Sebelum menguji login, pemilik proyek perlu memastikan apakah project Supabase lama masih ada, lalu mengisi `.env` sendiri di komputernya (jangan dikirim lewat chat atau GitHub).
