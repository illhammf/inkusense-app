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

## 2026-12-10 — Tahap 02: Keamanan autentikasi & manajemen sesi

### Tujuan
Memperbaiki C-02 dan memastikan sesi, logout, serta mode offline berperilaku aman.

### Perubahan dan alasan

| File | Perubahan | Alasan |
|---|---|---|
| `services/auth_local_storage.dart` (baru) | hanya email diingat; hapus `saved_password` | C-02 |
| `utils/auth_validators.dart` (baru) | validasi form | Pesan validasi jelas |
| `services/auth_error_message.dart` (baru) | pemetaan error | Tanpa detail internal |
| `services/auth_session_listener.dart` (baru), `main.dart` | pantau `signedOut`; migrasi password saat start | Status UI selaras dengan sesi |
| `services/auth_service.dart` | urutan sign-out; guard Google; error tidak dibungkus ulang | Kegagalan Google tidak menahan logout |
| `services/profile_service.dart` | akhiri sesi setelah hapus akun; tahan error sign-out saat gagal | Sesi akun terhapus tetap tersimpan |
| `screens/auth/login_screen.dart`, `register_screen.dart` | validasi, loading, cegah submit ganda | Spesifikasi tahap |
| `screens/profile_screen.dart`, `keamanan_akun_screen.dart` | navigasi diserahkan ke listener; pesan ramah | Satu jalur logout |
| `test/auth/`, `test/support/` (baru) | test autentikasi | Pencegah regresi |

Tidak diubah: desain UI, database/RLS, dependency, `pubspec.lock`, Gradle, manifest, `.env`.

### Keputusan keamanan
- Tidak ada penyimpanan token atau password buatan sendiri.
- Password lama dihapus, bukan dienkripsi.
- Data lokal lain tidak dihapus saat logout (M-06 ditunda).
- `allowBackup` tidak diubah tanpa persetujuan (M-13).

### Pengujian

| Pemeriksaan | Hasil |
|---|---|
| Test auth sebelum perbaikan | 9 dari 10 gagal sesuai cacat yang ada (pemulihan sesi sudah lulus) |
| Test hapus akun sebelum perbaikan | Jalur berhasil dan jalur offline gagal sesuai dugaan |
| `flutter pub get` | Berhasil; `pubspec.lock` tidak berubah |
| `flutter test` | 47/47 lulus |
| `flutter analyze` | 57 `info`, 0 error, 0 warning (sama dengan baseline) |
| Build APK | Tidak dijalankan pada tahap ini |
| Perangkat/emulator | Tidak dijalankan: tidak ada perangkat |
| Project Supabase asli | Tidak diuji; test memakai server HTTP palsu |

Test layar mengabaikan overflow tata letak dan assertion `ListTile background color` (muncul di Profil); periksa tampilannya di perangkat.

### Dibutuhkan dari pemilik proyek (NEEDS USER ACTION)
1. Aktifkan provider Email; tentukan "Confirm email" dan Site URL.
2. Aktifkan Anonymous sign-ins untuk mode tamu.
3. Google: aktifkan provider, isi `GOOGLE_WEB_CLIENT_ID`, buat OAuth client Android dengan SHA-1.
4. Siapkan RPC `delete_user_account` (bersama skema dan RLS, Tahap 03).
5. Uji di perangkat: register, login, tutup-buka aplikasi, logout.

### Rekomendasi tahap berikutnya
Tahap 03: skema database dan RLS.

Tidak ada commit, push, atau staging.

## 2026-12-10 — Tahap 03A: Desain database & RLS

### Aktivitas
Audit akses data di seluruh `lib/`, pembacaan mockup, lalu perancangan. Tidak ada SQL dijalankan, tidak ada migration, tidak ada kode aplikasi yang diubah.

### File
Baru: `DATABASE_DESIGN.md`, `DATABASE_ERD.md`, `DATABASE_RLS_MATRIX.md`, `DATABASE_IMPLEMENTATION_PLAN.md`. Diperbarui: roadmap, known issues, log ini.

### Keputusan desain (usulan)
Data anak terikat `child_profiles` dengan relasi banyak-ke-banyak; enam tabel `riwayat_*` diganti `communication_events` dan `quiz_attempts`; hapus akun lewat Edge Function.

### Pengujian
Tidak ada: tahap dokumentasi. Contoh SQL dan diagram belum divalidasi.

### Berikutnya
Persetujuan desain dan jawaban keputusan, lalu Tahap 03B.

## 2026-12-10 — Tahap 03B: Inspeksi database read-only & validasi desain

### Aktivitas
Menyusun query inspeksi read-only dan panduan menjalankannya, lalu meninjau ulang desain 03A dengan keputusan pemilik project.

### File
Baru: `docs/sql/00_database_introspection.sql` (24 query), `docs/sql/README.md`. Diperbarui: `DATABASE_DESIGN.md` (keputusan, bagian 13 validasi), `DATABASE_RLS_MATRIX.md`, `DATABASE_ERD.md`, `DATABASE_IMPLEMENTATION_PLAN.md` (implementasi menjadi 03C), roadmap, log ini.

### Koreksi desain utama
Satu owner per anak; pengalihan kepemilikan lewat RPC (v2); hapus akun dari dashboard ditolak dengan pesan jelas bila anak masih punya pendamping lain; tamu tidak mendapat baris `profiles`; backfill `profiles` untuk akun yang sudah ada; `birth_year` dihapus.

### Pengujian
Tidak ada SQL yang dijalankan, baik di Supabase maupun lokal. Sintaks query belum divalidasi terhadap database. File SQL diperiksa otomatis: hanya berisi `SELECT` (24 statement), tanpa kata kunci penulisan di luar komentar dan label teks.

### Berikutnya
Pemilik project menjalankan Q01–Q24 dan menyerahkan hasilnya; setelah ditinjau, Tahap 03C (migration).

## 2026-12-19 — Tahap 03B (lanjutan): hasil cek dashboard

- Dicatat di `docs/sql/01_inspection_results.md`: Email dan Confirm email aktif; Anonymous dan Google mati; Site URL `http://localhost:3000`; Redirect URLs kosong; 2 schema diekspos; auto-expose mati; 1 function di schema yang diekspos.
- Project aplikasi dipastikan `xiuxpanpxzmzljlggmeh` (Singapore) dengan mencocokkan `.env` tanpa menampilkan nilainya. Project `inkusense` (Mumbai) tidak dipakai.
- Konektor Supabase di sesi ini punya akses tulis, jadi tidak dipakai untuk menjalankan query (instruksi pemilik project). Tidak ada SQL yang dijalankan.
- Celah ditemukan: Q12 tidak menampilkan fungsi milik extension/`graphql_public`. Ditambahkan Q25.

## 2026-12-19 — Tahap 03B lanjutan: inspeksi read-only & desain kartu

### Inspeksi
- Koneksi MCP `supabase-inkusense-ro` dipastikan read-only: konfigurasi `read_only=true` untuk project Singapura; sesi `transaction_read_only = on`. Role `supabase_read_only_user` melewati RLS, sehingga angka nol benar-benar kosong.
- Q01–Q25 dijalankan satu per satu tanpa error. Database kosong: tidak ada tabel aplikasi, policy, bucket, trigger di `auth.users`, maupun akun.
- Dua function di schema yang diekspos adalah bawaan Supabase: `public.rls_auto_enable` (RLS otomatis, tidak bisa dipanggil langsung) dan placeholder `graphql_public.graphql` (`pg_graphql` tidak terpasang). Keduanya aman.
- Temuan baru: tabel baru otomatis memberi TRUNCATE/REFERENCES/TRIGGER/MAINTAIN ke `anon`/`authenticated`, dan function baru bisa dijalankan PUBLIC. Migration wajib mencabutnya.
- Selain Q01–Q25 hanya dijalankan cek sesi, pembacaan isi dua function bawaan, dan ACL-nya. Semuanya SELECT.

### Desain
- Keputusan pemilik project dicatat: koreksi bagian 13 disetujui; batas 10 anak; konten untuk `authenticated`; jadwal di v1.
- Kartu lintas kategori (`card_category_links`); warna per kartu lewat `color_role`; kata pembuka (`category_starters`); ungkapan cepat sebagai kartu `phrase`; saran tidak disimpan.
- `docs/DATABASE_SEED_PLAN.md` baru: 3 kategori, 3 pembuka, 30 kartu kata, 3 ungkapan.

### File
Diperbarui: `docs/sql/01_inspection_results.md`, `DATABASE_DESIGN.md`, `DATABASE_ERD.md` (ditulis ulang), `DATABASE_RLS_MATRIX.md`, `DATABASE_IMPLEMENTATION_PLAN.md`, roadmap, known issues, log ini. Baru: `DATABASE_SEED_PLAN.md`.

Tidak ada perubahan database, migration, atau kode aplikasi. Tidak ada staging, commit, atau push.
