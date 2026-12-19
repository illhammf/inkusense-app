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

## 2026-12-19 — Tahap 03C-1: migration di database uji (TERHENTI di gerbang koneksi)

### Keputusan yang diterima
Jawaban 14.6: warna opsi A; "Semua" = "saya mau"; toilet → Kebutuhan; selesai → Kebutuhan dan Kegiatan; berpakaian dan ganti baju tetap dua kartu; BAB = "buang air besar"; status jadwal di Riwayat pada v2; koneksi read-only Singapore dilepas sebelum ada data asli. Dicatat sebagai keputusan 14–21 di `DATABASE_DESIGN.md` bagian 12.

### Perbaikan desain: pembuka per kartu
Pembuka per kategori menghasilkan "saya mau lapar" dan "saya mau tolong". Desain baru:
- `card_categories.default_starter`: pembuka bawaan tab;
- `communication_cards.starter_override`: `mau`, `merasa`, atau `none`; null berarti ikut kategori;
- `starter_sequences` menggantikan `category_starters`.

Semua 33 kartu kata dan ungkapan diperiksa. lapar dan sakit diganti ke `merasa`; tolong, selesai, dan semua ungkapan ke `none`; toilet diucapkan "ke toilet".

### File
Baru:
- `supabase/migrations/` (9 file);
- `supabase/seed.sql`;
- `supabase/verification/rls_scenarios.sql`, `post_migration_checks.sql`, `seed_checks.sql`;
- `supabase/README.md`.

Diperbarui: `DATABASE_DESIGN.md`, `DATABASE_SEED_PLAN.md` (ditulis ulang), `DATABASE_ERD.md`, `DATABASE_RLS_MATRIX.md` (bagian 6 baru), `DATABASE_IMPLEMENTATION_PLAN.md`, roadmap, known issues, log ini.

### Penerapan ke database uji: TIDAK dilakukan
- Konfigurasi MCP `supabase-inkusense-test` dicek tanpa menampilkan token: `project_ref = kmjxxwxkfptksjvnqtjm` (cocok).
- Pemeriksaan read-only sebelum menulis gagal 4 kali dengan "Connection terminated due to connection timeout": 3× `execute_sql`, 1× `list_tables`. Isi schema `public` belum dapat dipastikan.
- Sesuai instruksi, pekerjaan berhenti di gerbang ini. Tidak ada migration, seed, atau uji yang dijalankan. Konektor lain tidak dipakai, dan project Singapore tidak disentuh.
- Akibatnya, SQL di `supabase/` **belum pernah divalidasi oleh PostgreSQL**. Satu kesalahan ditemukan lewat tinjauan manual dan langsung diperbaiki: constraint ungkapan meloloskan `starter_override` null, karena CHECK menerima NULL. Kini memakai `is not distinct from`.

### Pengujian
Tidak ada. Skenario 1–20 berstatus BELUM DIJALANKAN (`DATABASE_RLS_MATRIX.md` bagian 6). Skenario 12 dan bagian Edge Function di skenario 14 berstatus BELUM DIUJI.

Kode aplikasi dan `.env` tidak diubah. Tidak ada staging, commit, atau push.

### Berikutnya
Pemilik project memeriksa project uji di dashboard (kemungkinan dijeda, paket Free). Setelah koneksi pulih, 03C-1 dilanjutkan dari gerbang koneksi (`supabase/README.md`).

## 2026-12-19 — Tahap 03C-1 lanjutan: uji kering dan penerapan ke database uji

### Keputusan yang diterima
Dicatat sebagai keputusan 22–25 di `DATABASE_DESIGN.md` bagian 12:
- Batas 10 anak hanya menghitung anak milik (`owner`).
- Kategori nonaktif hanya terlihat oleh operator.
- Hanya kartu pertama yang menentukan pembuka. Pembuka harus bisa dihapus dan tidak boleh dobel bila anak memilih saya/mau/merasa sendiri; ini catatan UI 03C-4 (bagian 14.4).
- Mumbai diterapkan lewat MCP `apply_migration`; Singapore nanti hanya lewat Supabase CLI (`supabase/README.md`).

### Gerbang
Lewat MCP `supabase-inkusense-test` saja:
- `project_ref` = `kmjxxwxkfptksjvnqtjm`;
- schema `public` tanpa tabel (hanya function bawaan `rls_auto_enable`);
- belum ada migration, schema `private`, akun, atau bucket.

### Uji kering (satu transaksi, ROLLBACK)
- Sembilan migration, seed (dua kali), `rls_scenarios.sql`, `post_migration_checks.sql`, dan `seed_checks.sql` dijalankan dalam satu perintah `begin; … rollback;`.
- Isi file dimuat lebih dulu ke tabel sementara `zz_dry_run.files`, dicocokkan md5-nya dengan file asli (komentar dibuang, token sama), lalu dijalankan berurutan oleh satu blok `DO`.
- Dipastikan tidak ada BEGIN, COMMIT, atau ROLLBACK lain di dalamnya.
- Hasil: semua migration OK, uji RLS lulus, C00 0 pelanggaran.
- Setelah rollback, database kembali kosong. Schema `zz_dry_run` lalu dihapus dan dicek ulang.
- Bug di alat bantu (bukan di file asli): pemecah query `post_migration_checks.sql` menyisakan sebagian baris judul komentar. Diperbaiki, lalu setiap query dibuktikan sama dengan file asli.

### Uji yang diperketat
Dua uji di `rls_scenarios.sql` bisa lulus walaupun policy salah. Policy dan migration tidak diubah.
- **10e** memeriksa `count(*) >= 0`, yang selalu benar. Kini 10e harus melihat tepat 1 baris dari IngatKu, tutorial, kamus, dan `starter_sequences`. Kontrol baru 09-kontrol-h/i membuat datanya.
- **14d-bersih** hanya menghitung anak X. Kini menghitung kesepuluh anak A. Uji baru **14d-yatim**: tidak ada anak tanpa owner.
- **Bukti:** dua kesalahan sengaja dipasang di transaksi terpisah yang dibatalkan:
  - `starter_sequences_select` diganti `using (false)`;
  - penghapusan akun dibuat hanya menghapus anak yang punya riwayat.
  
  Hasilnya 162/165, dan yang gagal tepat 10e, 14d-bersih, dan 14d-yatim.
- Jumlah pemeriksaan naik dari 162 menjadi 165. Uji kering diulang dengan versi baru: 165/165 lulus.

### Penerapan ke project uji
- Sembilan migration diterapkan lewat `apply_migration` dari file asli. Versinya adalah waktu penerapan, `20261219032932` … `20261219033215` (`supabase/README.md`).
- Dua migration pertama tidak sengaja dikirim bersamaan. Keduanya berhasil, dan urutannya terbukti benar: `identity` bergantung pada `private_schema`, dan versinya 032932 < 032933. Migration berikutnya diterapkan satu per satu.
- Seed dijalankan dua kali: 3 kategori, 36 kartu, 39 tautan, 4 susunan. md5 isi keempat tabel sama persis di kedua putaran, jadi tidak ada data ganda dan ID tetap.
- Uji ulang:
  - `rls_scenarios.sql`: 165 dari 165 lulus, 2 BELUM DIUJI (12 Storage, 14-edge Edge Function); akun uji tersisa 0;
  - S01–S04 dan C00–C08: md5 sama dengan uji kering.
- `get_advisors` tidak tersedia di MCP uji. Lint advisor diperiksa lewat SQL: bersih, kecuali 0028/0029 untuk `create_child_profile` (disengaja) dan `rls_auto_enable` (bawaan Supabase). Lihat H-01, M-19, dan I-05 di `KNOWN_ISSUES.md`.
- Tidak ada timeout.

### File
- Diubah: `supabase/verification/rls_scenarios.sql` (uji diperketat), `supabase/README.md`.
- Dokumen: `DATABASE_DESIGN.md`, `DATABASE_RLS_MATRIX.md` (bagian 6), `DATABASE_SEED_PLAN.md`, `DATABASE_IMPLEMENTATION_PLAN.md`, roadmap, known issues, log ini.
- Migration dan `seed.sql` tidak diubah, karena tidak ada bug yang ditemukan di keduanya.

### Pengujian
Skenario 1–11 dan 13–20 LULUS di project uji. Skenario 12 dan bagian Edge Function di skenario 14 BELUM DIUJI.

Project Singapore, kode aplikasi, dan `.env` tidak disentuh. Tidak ada staging, commit, atau push.

### Berikutnya
Pemilik project mengecek Security Advisor dan daftar schema yang diekspos di dashboard project uji (M-19). 03C-2 (Singapore, lewat Supabase CLI) baru dimulai setelah ada instruksi.

## 2026-12-19 — Tahap 03C-1b: perbaikan setelah review independen

### Temuan review
Review independen mereproduksi 165/165, tetapi menemukan tiga celah.
1. **Trigger `schedule_completions_stamp`** berjalan pada setiap UPDATE. Saat akun pencatat dihapus, FK `ON DELETE SET NULL` ikut memicunya, sehingga `recorded_at` berubah menjadi waktu penghapusan.
2. **Kolom `created_at`** di `communication_events` dan `quiz_attempts` bisa diisi klien, karena `authenticated` punya INSERT tingkat tabel.
3. **`quiz_attempts.total_questions`** boleh 0.

### Perbaikan: migration baru `20261219001000_integrity_fixes.sql`
Sembilan migration lama tidak diedit.
- Trigger stempel dibuat ulang sebagai `before insert or update of status`.
- INSERT tingkat tabel dicabut dari `authenticated`, diganti INSERT per kolom tanpa `created_at`:
  - `communication_events`: `id, child_id, recorded_by, kind, text_content, sign_mode, occurred_at`;
  - `quiz_attempts`: `id, child_id, recorded_by, score, total_questions, occurred_at`.
- Check `total_questions > 0`.

Desain: V-29–V-31 (`DATABASE_DESIGN.md` 13.8).

### Uji baru (TDD)
**Uji yang ditambahkan**
- **`rls_scenarios.sql`:**
  - T-11 (3 pemeriksaan): `recorded_at` lama tetap setelah akun editor dihapus, `recorded_by` menjadi null, dan perubahan status tetap memberi stempel baru.
  - T-12 (6): `created_at` ditolak; kolom yang diizinkan tetap bisa dikirim; kirim ulang `on conflict (id) do nothing` aman.
  - T-13 (2): 0 soal ditolak, 1 soal diterima.
  - Total menjadi 176 pemeriksaan, plus 2 BELUM DIUJI.
- **`post_migration_checks.sql`:** aturan C00 baru, "kolom stempel server dapat diisi klien".

**RED: uji baru dijalankan pada database tanpa perbaikan**
- Dijalankan dalam transaksi yang dibatalkan.
- Hasil: 172/176. Yang gagal tepat empat:

  | Uji | Hasil yang didapat |
  |---|---|
  | T-12a | `ok:1` |
  | T-12b | `ok:1` |
  | T-13 | `ok:1` |
  | T-11 | `ok:2/0/2`, artinya `recorded_at` berubah |

- Semua kontrol lulus.
- C00 melaporkan INSERT `created_at` di kedua tabel.

**GREEN: uji kering dalam satu transaksi, ROLLBACK**
- Isinya: migration ke-10, seed dua kali, `rls_scenarios.sql`, dan semua pemeriksaan.
- Hasil:
  - 176/176;
  - T-12a/b ditolak dengan `permission denied`, T-13 ditolak oleh `quiz_attempts_total_questions_check`;
  - C00 kosong, C08 0;
  - snapshot seed sama di ketiga titik.
- Setelah rollback, trigger, constraint, dan hak lama kembali seperti semula. Migration tetap 9.

### Penerapan ke project uji Mumbai
- Lewat MCP `apply_migration`. Versi `20261219083154` (`integrity_fixes`); kini ada 10 migration.
- Uji ulang:
  - seed sekali lagi, snapshot tetap;
  - `rls_scenarios.sql` 176/176, 2 BELUM DIUJI (12 Storage, 14-edge Edge Function);
  - S01–S04 dan C01, C02, C04–C06 sama dengan uji kering; C00 kosong; C08 0.
- Schema bantu `zz_dry_run` dihapus dan dicek ulang. Tidak ada timeout.
- **Pengamatan akun:**
  - Saat gerbang awal ada 1 akun auth: bukan akun uji, bukan tamu, dengan baris `profiles`, tanpa anak atau data. Akun itu tidak disentuh dan emailnya tidak dibaca.
  - Pada pemeriksaan berikutnya jumlah akun 0.
  - Uji saya hanya menghapus akun palsu miliknya sendiri berdasarkan ID, di dalam transaksi yang dibatalkan. Akun tadi kemungkinan dihapus oleh pemilik project atau reviewer.
- **Efek samping yang dicatat, tidak diubah:** `schedules.updated_at` ikut berubah saat `created_by` menjadi null karena akun dihapus (trigger umum `set_updated_at`). Dinilai wajar.

### Hak `service_role` (diperiksa di project uji)
- Role: `rolbypassrls` = true, bukan superuser, tidak bisa login.
- Hak di ke-16 tabel hanya `TRUNCATE, REFERENCES, TRIGGER, MAINTAIN`; tidak ada SELECT, INSERT, UPDATE, atau DELETE.
- Tidak punya USAGE di schema `private`, EXECUTE `create_child_profile`, atau hak pada 3 sequence.
- Artinya Edge Function yang memakai service_role kelak belum bisa membaca atau menulis tabel. Diputuskan di 03C-5 (`KNOWN_ISSUES.md` M-20).

### Catatan untuk 03C-4
Ditulis di `DATABASE_IMPLEMENTATION_PLAN.md`, bagian "Aturan menulis data untuk 03C-4":
- `schedules` dan `schedule_completions` tidak boleh memakai upsert yang mengubah kolom kunci. Pakai insert dan update terpisah.
- Kirim ulang event memakai `ignoreDuplicates`.
- Jangan mengirim `created_at`.
- `total_questions` harus > 0 (M-05).

### Persiapan 03C-2 (tidak dijalankan ke Singapore)
**Instalasi CLI**
- Supabase CLI 3.7.0 dipasang di `~/.local/bin/supabase` milik `ilhamfirmansyah`, dari rilis GitHub resmi.
- sha256 cocok dengan `checksums.txt` rilis.

**File baru**
- `supabase/config.jsonc` dari `supabase init`; hanya `project_id` diubah menjadi `inkusense`.
  - `config validate`: valid, 0 error.
  - Isinya hanya rujukan `env(...)`, tanpa rahasia.
- `supabase/.gitignore` baru mengabaikan `.temp/`, `.branches/`, `.env*`, `functions/.env`, dan `signing_keys.json`.
  - Sebelumnya `.temp` hanya kebetulan terabaikan oleh pola `*.temp` di `.gitignore` root.

**Temuan penting dari `--help`**
- `db push`, `migration list`, `db query`, dan `db advisors` secara bawaan menarget database lokal, jadi wajib `--remote=<ref>`.
- `seed` hanya punya `buckets`; seed SQL dijalankan lewat `db push --include-seed`.
- `--yes` hanya diterima dari flag atau shell.
- `config push` akan mengirim pengaturan lokal seperti `site_url` 127.0.0.1, jadi dilarang.
- Dokumentasi Supabase memperingatkan agar `--include-seed` tidak dipakai untuk data contoh di produksi.
- Perilaku `db query -f` untuk banyak query belum diverifikasi.

**README dan batasan**
- Perintah persis untuk login, link, gerbang, dry run, push, seed, verifikasi, dan logout ditulis di `supabase/README.md`.
- Login, link, push, dan config push **tidak** dijalankan.
- Semua perintah `--help` dan `config validate` dijalankan dengan HOME sementara di luar repository.

### File
- **Baru:** `supabase/migrations/20261219001000_integrity_fixes.sql`, `supabase/config.jsonc`, `supabase/.gitignore`.
- **Diubah:** `supabase/verification/rls_scenarios.sql`, `supabase/verification/post_migration_checks.sql`, `supabase/README.md`.
- **Dokumen:** `DATABASE_DESIGN.md` (13.8), `DATABASE_RLS_MATRIX.md` (6.3), `DATABASE_IMPLEMENTATION_PLAN.md`, `DATABASE_SEED_PLAN.md`, roadmap, known issues (M-20 baru), dan log ini.

Project Singapore, kode aplikasi, dan `.env` tidak disentuh. Tidak ada staging, commit, atau push.

### Berikutnya
- 03C-2 (Singapore lewat CLI) menunggu instruksi.
- Pemilik project tetap perlu mengecek Security Advisor di dashboard project uji (M-19), atau memakai `supabase db advisors` setelah login.

## 2026-12-19 — Tahap 03C-2: penerapan ke project Singapore (dilaporkan pemilik project)

Dijalankan sendiri oleh pemilik project lewat Supabase CLI, mengikuti `supabase/README.md`. AI tidak menjalankan perintah apa pun ke Singapore dan tidak memverifikasinya langsung.

**Hasil yang dilaporkan**
- 10 migration dan seed diterapkan ke `xiuxpanpxzmzljlggmeh`.
- Uji RLS: 176 dari 176 lulus.
- Security Advisor sama dengan Mumbai.

**Bukti tidak langsung di repository**
- Perubahan 03C-1b sudah di-commit pemilik project (`08153ec`); working tree bersih.
- `supabase/.temp/` (hasil `supabase link`) ada dan diabaikan Git.

**Dokumen**
- M-19 ditutup.
- Status 03C-2 dicatat di roadmap, `DATABASE_IMPLEMENTATION_PLAN.md`, `DATABASE_DESIGN.md`, `DATABASE_RLS_MATRIX.md`, `DATABASE_SEED_PLAN.md`, `KNOWN_ISSUES.md` (H-01, M-19, L-10), dan `supabase/README.md`.

**Berikutnya:** 03C-4a (profil anak dan riwayat di aplikasi). Rencana menunggu persetujuan.

## 2026-12-19 — Tahap 03C-4a: profil anak dan riwayat di aplikasi

Rencana disetujui dengan koreksi 1–7. Database, migration, `.env`, papan SimbolKu, dan fungsi alarm tidak diubah. Tidak ada file yang dihapus. Tidak ada staging, commit, atau push. Tidak ada pengujian ke Singapore.

### Yang dikerjakan
**Profil anak (A)**
- `ChildProfileService`: daftar dari `child_profiles` (`id, display_name`), buat lewat RPC `create_child_profile`. RPC tidak pernah diulang otomatis.
- `ChildGate` + `ChildGateScreen` setelah login/daftar dan saat aplikasi dibuka ulang. Aturannya di `TECHNICAL_ARCHITECTURE.md` 4.1. Tamu, offline, dan gagal memuat selalu berakhir di Home.
- `WelcomeProfileScreen` (sebelumnya tidak terpakai) menjadi layar buat profil: hanya nama panggilan (maks. 60 karakter), "Nanti saja" diingat per akun.
- `PilihAnakScreen`: pilih, ganti, tambah anak; dibuka dari gerbang, Profil, Riwayat, dan pesan "Buat profil anak".
- `ActiveChildStore`: anak aktif per akun di perangkat.

**Riwayat (B)**
- `RiwayatService` ditulis ulang untuk `communication_events` dan `quiz_attempts` anak aktif:
  - UUID dari klien;
  - `occurred_at` dikirim UTC dan ditampilkan lokal;
  - tanpa `created_at`/`recorded_by`;
  - upsert `ignoreDuplicates` dengan satu kali kirim ulang memakai `id` yang sama.
- Batas data:
  - `text_content` maksimal 5000 karakter (lebih panjang ditolak dengan pesan, tidak dipotong);
  - skor kuis dibulatkan 0–100.
- Memuat: `order occurred_at desc`, `limit 200` per tabel, banner "Menampilkan riwayat terbaru". Batas 50 dan penghapusan otomatis dibuang. `clearAllRiwayat` dihapus (tidak ada pemanggil).
- EkspresiKu, CaptionKu, SimbolKu (hanya fungsi simpan dan status tombolnya), IsyaratKu (lewat `RiwayatService` dengan `sign_mode`), dan IngatKu (`QuizSaveButton`, satu `id` per hasil kuis):
  - tombol simpan nonaktif selama menyimpan;
  - pesan sukses hanya bila tersimpan.
- JadwalKu: dua log "Menambah Jadwal" dan import-nya dihapus. Penjadwalan alarm tidak berubah.
- Layar Riwayat:
  - status terpisah untuk kosong, gagal memuat (dengan "Coba lagi"), tamu, tanpa anak aktif, dan backend tidak tersedia;
  - chip JadwalKu dihapus.

**Profil dan hapus akun (C)**
- `updateProfile`: hanya PATCH `full_name`/`phone` ke `profiles`, tanpa email dan tanpa insert, dengan pesan jelas bila gagal.
- `deleteAccount`: melempar `AccountDeletionUnavailableException` tanpa permintaan jaringan.
- Keamanan Akun langsung menampilkan "Hapus akun belum tersedia", tanpa logout.

### Temuan dan perbaikan selama pengerjaan
- Skrip edit mengubah akhir baris CRLF menjadi LF di `jadwalku_screen.dart`, `splash_screen.dart`, dan `welcome_profile_screen.dart` (diff sempat 4.448 baris). Sudah dikembalikan ke CRLF. Diff JadwalKu kini hanya 16 baris yang dihapus.
- "Nanti saja" di pemilih anak (lebih dari satu anak) awalnya tidak diingat. Sekarang ikut diingat, sesuai koreksi 5: pemilih tidak muncul lagi saat aplikasi dibuka ulang, tetapi tetap muncul setelah login (keputusan 2).

### Hasil uji
- `flutter analyze`: 51 info, semuanya `deprecated_member_use` di kode lama. Tidak ada error atau warning (baseline 57 info).
- `flutter test`: **149/149 lulus** (baseline 47).
  - Server palsu baru `test/support/fake_backend.dart`.
  - File test baru: `child_profile_test`, `child_gate_test`, `riwayat_service_test`, `profile_service_test`, `widgets/child_profile_screens_test`, `widgets/riwayat_widgets_test`, `app/source_rules_test`.
  - Test lama yang disesuaikan: `auth_flow_test` (hapus akun) dan `offline_safety_test`.
- Uji mutasi:
  - 13 aturan sengaja dirusak satu per satu: waktu UTC, tombol nonaktif, cek ulang setelah koneksi putus, limit 200, banner, anak tersimpan saat offline, anak hilang dihapus, "Nanti saja", batas 5000, pembulatan skor, tombol kuis, keyboard, dan email di `profiles`.
  - Semua tertangkap test. File dipulihkan.
- Test waktu dan riwayat juga dijalankan dengan `TZ=Asia/Jakarta`: 41/41 lulus.
- Tata letak layar buat profil diuji pada 320×568 dan 360×640, huruf 2×, keyboard 260 px. Kolom nama dan tombol tetap di atas keyboard, tanpa overflow.
- **Belum diuji di perangkat atau terhadap server asli** (`KNOWN_ISSUES.md` M-22).

### Langkah uji manual di HP (project Singapore, akun uji)
1. **Daftar/login akun baru.** Layar "Kenalan Dulu Yuk!" muncul dan hanya meminta nama panggilan. Ketuk "Nanti saja" → Home. Tutup dan buka aplikasi → langsung Home, layar buat profil tidak muncul lagi.
2. **Simpan tanpa anak.** Di EkspresiKu, simpan kalimat → pesan oranye "Tidak tersimpan: belum ada profil anak aktif" dengan tombol "Buat profil anak". Ketuk tombol itu, buat anak "Ani" → kembali.
3. **Simpan dengan anak.** Simpan lagi → "Tersimpan ke Riwayat Ani." Ulangi untuk CaptionKu, SimbolKu, IsyaratKu (coba SIBI dan BISINDO), dan IngatKu. Selama menyimpan, tombol tidak bisa diketuk dua kali. Tombol kuis berubah menjadi "Sudah Tersimpan".
4. **Riwayat.** Semua item muncul dengan jam lokal yang benar (WIB), terbaru di atas. Detail IsyaratKu menampilkan mode isyarat. Detail IngatKu menampilkan "Skor X dari 100 (N soal)". Tidak ada chip JadwalKu.
5. **Waktu di server** (dashboard, Table Editor): `occurred_at` sama dengan jam simpan dikurangi 7 jam (UTC). `score` berupa angka bulat dan `total_questions` > 0.
6. **Offline.**
   - Mode pesawat lalu simpan → pesan "periksa koneksi internet", bukan sukses.
   - Buka Riwayat → "Gagal memuat riwayat" dengan "Coba lagi", bukan "Belum ada riwayat".
   - Nyalakan jaringan, lalu ketuk Coba lagi.
7. **Buat anak saat koneksi putus.** Di Profil → Profil Anak → Tambah anak, matikan jaringan tepat setelah menekan SIMPAN. Aplikasi memeriksa daftar anak, bukan mengulang otomatis. Setelah jaringan kembali, pastikan tidak ada anak dobel.
8. **Dua anak.** Tambah anak "Budi". Logout lalu login → pemilih anak muncul. Pilih Budi; Riwayat kini kosong untuk Budi dan "Riwayat Budi" tampil. Ganti ke Ani dari Profil → riwayat Ani kembali.
9. **Anak dihapus di server.** Hapus anak aktif lewat dashboard, lalu buka ulang aplikasi. Pesan "Profil anak aktif tidak ditemukan lagi" muncul dan pemilih anak terbuka.
10. **Tamu.** Masuk sebagai tamu → langsung Home. Simpan di fitur mana pun → "mode tamu tidak menyimpan riwayat". Riwayat menampilkan "Mode tamu".
11. **CaptionKu panjang.** Teks lebih dari 5000 karakter → pesan menyebut jumlah karakter, data tidak dipotong.
12. **Profil.** Edit Profil (nama, HP) → tersimpan. Di dashboard, `profiles` hanya berubah `full_name`/`phone`.
13. **Hapus akun.** Keamanan → Hapus Akun → dialog "Hapus akun belum tersedia". Tetap masuk dan data utuh.
14. **Tampilan.** Di HP layar kecil dengan ukuran font terbesar, buka layar buat profil dan ketuk kolom nama. Kolom dan tombol SIMPAN tetap terlihat di atas keyboard.
15. **JadwalKu.** Tambah jadwal tunggal dan massal → alarm tetap berbunyi seperti sebelumnya, dan tidak ada entri jadwal di Riwayat.

### Berikutnya
- Uji manual di HP (di atas) — NEEDS USER ACTION.
- Sisa 03C-4 (papan SimbolKu/konten, jadwal ke `schedules`) dan 03C-5 (hapus akun) menunggu instruksi.

## 2026-12-19 — Perbaikan IsyaratKu: model tidak termuat

Laporan dari HP: tangan terdeteksi, tetapi huruf selalu "-" dan inferensi 0 µs. Logika prediksi, ambang, dan stabilisasi tidak diubah. Tidak ada file yang dihapus. Tidak ada staging, commit, atau push.

### Penyebab
`pubspec.yaml` hanya mendaftarkan `assets/ml/`. Entri folder Flutter tidak menyertakan isi subfolder, sehingga model, label, dan scaler di `assets/ml/Sibi/` dan `assets/ml/Bisindo/` tidak ikut ter-bundle. `Interpreter.fromAsset` gagal, dan `processLandmarks` keluar diam-diam karena model belum siap. Test aset baru mereproduksinya: keempat test path gagal dengan "tidak terdaftar" sebelum `pubspec.yaml` diubah.

### Yang dikerjakan
1. **Aset.** Enam file didaftarkan satu per satu: `.tflite`, label, dan scaler untuk SIBI dan BISINDO. `hand_landmarker.task` tidak didaftarkan karena tidak dipakai lewat aset Flutter. Plugin memuat `hand_landmarker.task` dari aset Android-nya (`MyHandLandmarker.kt`, `setModelAssetPath`). Lihat `KNOWN_ISSUES.md` L-11.
2. **Pesan di layar.**
   - `ModelStatusBanner` baru ditempatkan di bawah kamera. Isinya "Memuat model SIBI…" saat memuat, atau kotak merah "Model SIBI gagal dimuat…" beserta detail galat dan tombol "Coba lagi".
   - Pesan untuk mode yang belum punya model: "belum tersedia".
3. **Ganti mode cepat.**
   - `SerialLatestLoader` menjalankan pemuatan satu per satu. Permintaan yang sudah digantikan sebelum mulai dilewati.
   - Pemuatan yang sedang berjalan hanya dipasang bila modenya masih yang terakhir dipilih; kalau tidak, interpreternya ditutup.
   - Di provider, hanya permintaan terakhir yang boleh mengubah status.
   - `processLandmarks` juga memastikan model yang aktif sesuai mode yang dipilih.
4. **Setelah dispose.** `notifyListeners` diabaikan setelah provider di-dispose. Ini berlaku ketika pemuatan model atau simpan riwayat selesai setelah pengguna keluar.
5. **Test aset.** `ml_assets_test` memastikan setiap path di `SignLanguageAssetConfig` terdaftar di `AssetManifest` dan bisa dibaca dari `rootBundle`. Test juga memastikan label tidak kosong, panjang scaler sama dengan jumlah fitur, dan `hand_landmarker.task` tidak ikut ter-bundle.

### Hasil uji
- `flutter analyze`: 51 info, semuanya `deprecated_member_use` di kode lama. Tidak ada error atau warning. Kode keluar 1 karena info dianggap fatal secara bawaan; dengan `--no-fatal-infos` kode keluar 0 (`KNOWN_ISSUES.md` L-07).
- `flutter test`: **171/171 lulus** (sebelumnya 149). File test baru di `test/isyaratku/`:
  - `ml_assets_test`: 7 test;
  - `serial_latest_loader_test`: 5 test;
  - `isyaratku_provider_test`: 10 test.
- Di `flutter test` (Linux), pustaka native TFLite tidak tersedia, sehingga pemuatan model selalu gagal. Ini dipakai untuk menguji jalur gagal. Jalur berhasil (model benar-benar dipasang, termasuk pembuangan hasil mode lama di dalam service) hanya bisa dibuktikan di HP.
- Uji mutasi, satu per satu lalu dipulihkan. Semuanya tertangkap test:
  - aset per file dikembalikan ke `assets/ml/`;
  - guard dispose dihapus;
  - cek "permintaan terakhir" di provider dihapus;
  - status gagal tidak diisi;
  - loader tidak melewati permintaan lama;
  - loader tanpa cek mode terakhir;
  - loader tanpa antrean.

### Langkah uji manual di HP
1. Buka IsyaratKu (SIBI). Sebentar tampil "Memuat model SIBI…", lalu hilang. Tidak ada kotak merah.
2. Tunjukkan huruf SIBI. Huruf muncul (bukan "-"), dan angka µs di pojok kamera lebih dari 0.
3. Ganti ke BISINDO, tunggu "Memuat model BISINDO…" hilang, lalu tunjukkan huruf dengan dua tangan.
4. Ketuk SIBI/BISINDO bergantian dengan cepat beberapa kali, berhenti di satu mode. Setelah selesai memuat, mode yang terakhir dipilih yang aktif, dan huruf yang dikenali sesuai mode itu.
5. Buka IsyaratKu lalu segera tekan kembali sebelum model selesai dimuat. Tidak ada crash.
6. Susun kalimat, tekan simpan, lalu segera kembali. Tidak ada crash.
7. Bila kotak merah muncul, catat teks "Detail", lalu coba ketuk "Coba lagi".

### Berikutnya
- Uji manual di HP (di atas) — NEEDS USER ACTION.
