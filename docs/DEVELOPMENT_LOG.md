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

## 2026-12-10 — Tahap 01: Konfigurasi & inisialisasi Supabase

### Tujuan
Memperbaiki C-01 dan memastikan aplikasi aman saat backend tidak tersedia.

### Perubahan dan alasan

| File | Perubahan | Alasan |
|---|---|---|
| `pubspec.yaml` | asset `.env` | Akar masalah C-01 |
| `.env.example` (baru) | nama variabel tanpa nilai | Templat |
| `.env` (lokal, di-ignore) | nilai kosong | Agar build berjalan |
| `lib/main.dart` | inisialisasi lewat `SupabaseService.initialize`; log hanya tipe error | Satu pintu, tanpa kebocoran nilai |
| `lib/services/supabase_service.dart` | inisialisasi, validasi URL/key, tolak secret key, `clientOrNull` | Konfigurasi valid saja yang dipakai |
| `lib/constants/app_constants.dart` | aman bila dotenv belum dimuat | `.env` kosong tidak boleh crash |
| `profile`, `riwayat`, `simbolku`, `tutorial_isyarat` service | client menjadi getter | Crash saat offline |
| `jadwalku_screen`, `profile_screen`, `isyaratku_provider`, `dictionary_service` | akses lewat `SupabaseService` | Sama |
| `test/` (baru) | 5 file test | Reproduksi C-01 dan pencegah regresi |
| `README.md` (baru) | petunjuk konfigurasi | Permintaan tahap |

Tidak diubah: skema database, desain UI, alur login/register, dependency, `pubspec.lock`, konfigurasi Gradle/Kotlin, `.gitignore` (sudah benar).

### Pengujian

| Pemeriksaan | Hasil |
|---|---|
| Test sebelum perbaikan | Gagal sesuai dugaan: `FileNotFoundError` (C-01), `NotInitializedError`, assertion `Supabase.instance` |
| `flutter pub get` | Berhasil; `pubspec.lock` tidak berubah |
| `flutter test` | 23/23 lulus |
| `flutter analyze` | 57 `info`, 0 error, 0 warning (jumlah sama dengan Tahap 00) |
| `.env` berisi nilai palsu | Sampai ke SDK, inisialisasi berhasil |
| `.env` 0 byte | dotenv melempar `EmptyEnvFileError`; ditangani `main.dart`/`AppConstants` (`main()` sendiri tidak dieksekusi dalam test) |
| Tanpa `.env` | Build asset gagal (diharapkan) |
| `flutter build apk --debug` | Gagal sekali (heap 2 GB), berhasil dengan heap sementara 4 GB; APK memuat `.env` kosong |
| Perangkat/emulator | Tidak dijalankan: tidak ada perangkat |
| Koneksi Supabase asli | Tidak diuji: tidak ada kredensial |

### Catatan
- Smoke test UI mengabaikan overflow tata letak karena font test lebih lebar. Muncul di alur splash→login dan di SimbolKu; periksa di perangkat.
- APK debug lama di `build/` tertimpa oleh build ini. Heap dump dari build gagal sudah dihapus.
- `docs/tampilan_rancangan/` (milik pengguna, belum di-track) tidak disentuh dan belum ditinjau.
- Tidak ada commit, push, atau staging.

### Dibutuhkan dari pemilik proyek
1. Pastikan apakah project Supabase lama masih ada.
2. Isi `.env` di komputer sendiri.
3. Jalankan di perangkat Android: register, login, restart, logout.

### Rekomendasi tahap berikutnya
Perbaiki C-02 (password teks biasa) sebelum akun asli dipakai untuk pengujian. Tidak membutuhkan akses dashboard.
