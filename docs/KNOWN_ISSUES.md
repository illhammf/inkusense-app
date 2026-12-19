# InkuSense — Known Issues

Terakhir diperbarui: 2026-12-19 (perbaikan IsyaratKu: model tidak termuat). Berstatus **OPEN** kecuali disebut lain. Nomor baris merujuk kode saat audit Tahap 00.

**Keyakinan:**
- **Terbukti** = terlihat langsung di source/konfigurasi/output tool (belum tentu direproduksi di perangkat).
- **Dugaan** = perlu pengujian atau akses server untuk dipastikan.

## CRITICAL

### C-01 — Konfigurasi Supabase tidak akan pernah termuat — ✅ RESOLVED (Tahap 01)
- **Penyebab:** `.env` tidak terdaftar di `flutter.assets`, padahal `flutter_dotenv` membaca lewat `rootBundle`.
- **Perbaikan:** `.env` didaftarkan sebagai asset; `.env.example` dan `README.md` dibuat. Sekalian diperbaiki: `.env` 0 byte (`EmptyEnvFileError`) akan membuat `AppConstants` crash saat startup.
- **Verifikasi:** test memuat `.env` dari asset bundle; nilai palsu sampai ke SDK; APK debug memuat `assets/flutter_assets/.env`.
- **Belum diverifikasi:** koneksi dan login ke project Supabase asli (**BLOCKED**: kredensial dan perangkat).
- **Konsekuensi:** build gagal bila `.env` tidak ada; jalankan `cp .env.example .env`.

### C-02 — Password disimpan sebagai teks biasa dan terisi ulang setelah logout — ✅ RESOLVED (Tahap 02)
- **Penyebab:** `login_screen.dart` menulis `saved_password` ke SharedPreferences dan mengisi ulang kolom password setelah logout.
- **Perbaikan:** password tidak lagi ditulis di mana pun; nilai lama dihapus saat aplikasi dibuka dan saat layar login dibuka; hanya email yang diingat. Data lain tidak disentuh.
- **Verifikasi:** test (`test/auth/`) membuktikan nilai lama terhapus, tidak ada nilai preferensi yang memuat password setelah login, dan kolom password kosong setelah logout.
- **Belum diverifikasi:** pada perangkat asli. Migrasi berjalan saat pengguna membuka versi baru; salinan di backup Android lama tidak dapat dihapus dari aplikasi (lihat M-13).

## HIGH

### H-01 — Skema database dan RLS tidak ada di repository
- **Lokasi:** repository (tidak ada `.sql`/`supabase/`)
- **Dampak:** Backend tidak dapat direproduksi; isolasi data antar pengguna tidak dapat diverifikasi. `updateKontakPendamping`, `deleteKontakPendamping`, dan `deleteRiwayat` memfilter hanya `id`, jadi keamanannya sepenuhnya bergantung RLS.
- **Keyakinan:** Ketiadaan skema terbukti; kondisi RLS di server UNKNOWN.
- **Rekomendasi:** ekspor skema project lama (bila ada) atau rancang migration; aktifkan RLS dan uji dengan dua akun. Status: **NEEDS IMPLEMENTATION**.
- **Perkembangan 2026-12-19 (03C-1):** migration v1 dengan RLS, seed, dan uji skenario sudah ada di `supabase/`.
- **Perkembangan 2026-12-19 (03C-1 lanjutan):** **SEBAGIAN TERBUKTI.**
  - Di project uji Mumbai `kmjxxwxkfptksjvnqtjm`, 9 migration dan seed sudah diterapkan, dan uji skenario lulus 165 dari 165 (`DATABASE_RLS_MATRIX.md` bagian 6).
  - Belum terbukti saat itu: project Singapore (03C-2), Storage (skenario 12), Edge Function hapus akun (03C-5), dan aplikasi (03C-4).
  - `get_advisors` tidak tersedia di MCP uji. Sebagai pengganti, lint Security/Performance Advisor diperiksa lewat SQL:
    - bersih: 0001 (FK tanpa index), 0003 (`auth.uid()` per baris), 0007, 0008, 0002/0010 (view), 0011 (`search_path`), 0013 (RLS mati), 0014 (extension di `public`), 0015 (`user_metadata` di policy), 0017;
    - ditemukan: 0028/0029 (function SECURITY DEFINER yang bisa dijalankan) untuk `public.create_child_profile` (disengaja, lihat I-05) dan `public.rls_auto_enable` (bawaan Supabase, I-05).
  - Security Advisor resmi dan daftar schema yang diekspos: M-19 (ditutup di 03C-2).
- **Perkembangan 2026-12-19 (03C-1b):** review independen menemukan tiga celah integritas. Ketiganya diperbaiki lewat migration ke-10 (`DATABASE_DESIGN.md` 13.8):
  - `recorded_at` status jadwal berubah saat akun pencatat dihapus;
  - `created_at` riwayat dan skor kuis bisa dikirim klien;
  - `total_questions` boleh 0.

  Uji baru gagal sebelum perbaikan (172/176) dan lulus sesudahnya. Project uji kini 10 migration, 176/176 lulus.
- **Perkembangan 2026-12-19 (03C-2):** 10 migration dan seed diterapkan ke project Singapore lewat Supabase CLI. Uji RLS 176/176 dan Security Advisor sama dengan Mumbai (dilaporkan pemilik project, tidak diverifikasi langsung oleh AI). Yang belum terbukti: Storage (skenario 12), Edge Function hapus akun (03C-5), dan aplikasi (03C-4).

### H-02 — "Berhasil disimpan" tampil walaupun tidak tersimpan — ✅ RESOLVED (03C-4a, belum diuji di perangkat)
- **Lokasi lama:** `lib/services/riwayat_service.dart:71, 139-142`; pemanggil: `ekspresiku_screen.dart` (`_onSimpan`), `captionku_screen.dart` (`_onSimpan`), `result_screen.dart:123-132`
- **Penyebab lama:** `addRiwayat` mengembalikan `null` untuk tamu atau saat error; pemanggil tidak memeriksa hasil.
- **Dampak:** Pengguna percaya data tersimpan; data penelitian bisa hilang tanpa jejak.
- **Perbaikan (03C-4a):** `saveEvent`/`saveQuizAttempt` mengembalikan `SaveResult`. Kelima fitur menampilkannya lewat `showRiwayatSaveResult`: pesan sukses hanya untuk `saved`; tamu, tanpa anak aktif (dengan tombol "Buat profil anak"), teks > 5000, koneksi, dan penolakan server punya alasan sendiri. Tombol simpan nonaktif selama menyimpan. Dibuktikan dengan test dan uji mutasi; belum di perangkat.

### H-03 — Jadwal massal: alarm tidak bisa dibatalkan dan layar alarm tidak muncul
- **Lokasi:** `lib/screens/jadwalku_screen.dart:1209` (ID `<millis>_<n>`), `:481`, `lib/main.dart:126`
- **Penyebab:** 8 karakter terakhir ID mengandung `_` sehingga `int.parse` melempar `FormatException`. Selain itu ID alarm massal dihitung dari waktu jadwal, bukan dari ID jadwal.
- **Dampak:** Menghapus jadwal massal memicu exception dan alarm tetap aktif; saat berbunyi, `AlarmRingScreen` tidak ditemukan. Dua jadwal berjam sama saling menimpa alarm.
- **Keyakinan:** Terbukti dari logika kode.
- **Rekomendasi:** satu fungsi pembuat ID integer, disimpan di data jadwal dan dipakai untuk set, cari, dan batal.

### H-04 — Alarm "Harian"/"Mingguan" hanya berbunyi sekali
- **Lokasi:** `lib/services/notification_service.dart` (`scheduleAlarm`), `lib/screens/alarm_ring_screen.dart` (`_stopAlarm`)
- **Penyebab:** satu `Alarm.set` tanpa penjadwalan ulang. Opsi ulang hanya memengaruhi tampilan daftar.
- **Dampak:** Anak/caregiver tidak diingatkan pada hari berikutnya.
- **Keyakinan:** Terbukti dari logika kode; perlu konfirmasi di perangkat.

### H-05 — Hapus akun dapat menghapus sebagian data lalu gagal — SEBAGIAN (penghapusan sebagian sudah dihentikan, 03C-4a)
- **Lokasi:** `lib/services/profile_service.dart:209-224`
- **Penyebab:** kontak pendamping dihapus lebih dulu, lalu RPC `delete_user_account` (keberadaannya UNKNOWN). Bila gagal: logout global dan pesan error. Riwayat dan profil tidak disentuh klien.
- **Dampak:** Data hilang sebagian, akun tetap ada. Play Store mewajibkan penghapusan akun yang berfungsi.
- **Keyakinan:** Alur terbukti.
- **Sudah diperbaiki (Tahap 02):** bila RPC berhasil, sesi di perangkat sekarang diakhiri (sebelumnya sesi akun yang sudah terhapus tetap tersimpan); bila gagal saat offline, pesan SDK mentah tidak lagi tampil.
- **Sudah diperbaiki (03C-4a):** aplikasi tidak lagi menghapus apa pun dari klien. "Hapus Akun" langsung menampilkan pesan bahwa fitur ini belum tersedia; tidak ada permintaan jaringan dan pengguna tetap masuk (`ProfileService.deleteAccount`, test `profile_service_test.dart` dan `auth_flow_test.dart`). RPC `delete_user_account` tidak dipanggil lagi.
- **Masih terbuka:** hapus akun yang berfungsi. Dikerjakan di 03C-5 (Edge Function `delete-account`). Tetap syarat Play Store (H-09).

### H-06 — Mode offline terbatas dan konten tidak tersedia offline — SEBAGIAN
- **Sudah diperbaiki (Tahap 01):** crash akibat `Supabase.instance` diakses tanpa backend (sempat direproduksi lewat test di empat service).
- **Masih terbuka:** tanpa backend, aplikasi berhenti di layar login; Home tidak dapat dicapai. Konten SimbolKu/IngatKu hanya dari database, jadi papan AAC kosong pada instalasi tanpa jaringan. Dikerjakan di Tahap 07.

### H-07 — Tidak ada peran caregiver/operator maupun pengelolaan konten
- **Dampak:** Arahan dosen #8 dan #9 belum terpenuhi; konten sama untuk semua anak dan hanya bisa diubah lewat dashboard. "Kontak Pendamping" hanyalah daftar kontak.
- **Keyakinan:** Terbukti. Status: **NEEDS IMPLEMENTATION**.

### H-08 — Test masih minim dan belum ada CI — SEBAGIAN
- **Dampak:** Regresi tidak terdeteksi saat memperbaiki bug.
- **Kondisi:** Tahap 01 menambah test konfigurasi, inisialisasi, dan smoke test offline; Tahap 02 menambah test autentikasi (SDK asli, server HTTP palsu). 03C-4a menambah test profil anak, gerbang, riwayat, profil, dan tata letak (149 test). Logika jadwal dan layar fitur yang memakai plugin (TTS, mikrofon, kamera) belum diuji; untuk layar itu ada pemeriksaan sumber kode (`test/app/source_rules_test.dart`).

### H-09 — Belum siap Play Store
- **Lokasi:** `android/app/build.gradle.kts:38`, `AndroidManifest.xml`, `proguard-rules.pro`
- **Rincian:** `targetSdk = 33` di bawah syarat Play (minimal 35 sejak Agustus 2025; cek syarat terbaru sebelum rilis). `USE_EXACT_ALARM` dan `USE_FULL_SCREEN_INTENT` dibatasi kebijakan Play. `-ignorewarnings` dapat menyembunyikan class yang hilang pada build release.
- **Keyakinan:** Nilai terbukti; hasil review Play = dugaan.

## MEDIUM

| ID | Masalah | Lokasi | Dampak / catatan | Keyakinan |
|---|---|---|---|---|
| M-01 | Grid belum 3×3 | `pages/simbolku_page.dart:292` (2 kolom), kuis IngatKu (2 kolom) | Arahan dosen #4 belum terpenuhi; hanya menu Home yang 3 kolom | Terbukti |
| M-02 | "Hari Ini Saja" tidak dipersistenkan | `jadwalku_screen.dart:763-781` | Jadwal muncul lagi setelah layar dibuka ulang (`saveSchedules` tidak dipanggil) | Terbukti |
| M-03 | ✅ RESOLVED (03C-4a). Sebelumnya: riwayat dibatasi 50 per fitur, sisanya dihapus permanen | `riwayat_service.dart` | Tidak ada lagi penghapusan otomatis. Tampilan memuat 200 terbaru per tabel (`order occurred_at desc`, `limit 200`) dan menampilkan "Menampilkan riwayat terbaru" bila batas tercapai. Riwayat lebih lama belum bisa dilihat di aplikasi (belum ada "muat lagi") | Terbukti (test) |
| M-04 | SEBAGIAN (03C-4a). Error ditelan; satu tabel gagal mengosongkan seluruh riwayat | `riwayat_service.dart`, `profile_service.dart` | Riwayat: gagal memuat kini tampil sebagai "Gagal memuat riwayat" dengan "Coba lagi", terpisah dari "belum ada data". Masih terbuka: `getProfile` dan `getKontakPendamping` mengembalikan kosong saat error | Terbukti |
| M-05 | ✅ RESOLVED (03C-4a). Sebelumnya: riwayat kuis `total_questions = 0`, skor diurai dari teks UI | `result_screen.dart`, `riwayat_service.dart` | Skor dikirim sebagai bilangan bulat 0–100 (dibulatkan) dan `total_questions` sebagai angka > 0. Satu hasil kuis memakai satu `id`, jadi simpan ulang tidak dobel | Terbukti (test) |
| M-06 | Data lokal tidak dipisah per akun dan tidak dibersihkan saat logout | `jadwal_service.dart`, cache lain | Jadwal anak A terlihat akun B. Belum dikerjakan di Tahap 02: data lokal sengaja tidak dihapus saat logout agar tidak ada jadwal hilang | Terbukti |
| M-07 | SEBAGIAN (03C-4a). Aturan tamu tidak konsisten | `jadwalku_screen.dart` (jadwal massal tanpa cek) | IsyaratKu kini menyimpan lewat `RiwayatService` dengan cek tamu dan batas yang sama seperti fitur lain. Masih terbuka: aturan tamu untuk jadwal (jadwal masih lokal) | Terbukti |
| M-08 | Alur auth belum lengkap — SEBAGIAN | `auth_service.dart`, layar auth | Listener session dan pesan error ramah sudah ada (Tahap 02). Belum ada reset password dan deep link verifikasi; Google Sign-In & tamu **NEEDS USER ACTION** | Terbukti (kode); konfigurasi UNKNOWN |
| M-09 | Post-processor BISINDO nonaktif; akurasi model tidak terdokumentasi | `isyaratku_provider.dart` (`_processLandmarksBisindo`) | Hasil BISINDO bisa tidak stabil. Sengaja tidak diubah pada perbaikan M-23 (logika prediksi, ambang, dan stabilisasi tidak disentuh) | Terbukti (nonaktif); akurasi UNKNOWN |
| M-10 | Klaim privasi "100% lokal, suara tidak dikirim" perlu diverifikasi | `privacy_policy_screen.dart`, CaptionKu | `speech_to_text` memakai recognizer Android yang dapat memproses di server penyedia | Dugaan |
| M-12 | Build APK gagal `Java heap space` saat Jetifier dengan `-Xmx2G` | `android/gradle.properties` | Terjadi sekali pada Tahap 01; berhasil dengan `GRADLE_OPTS=-Dorg.gradle.jvmargs=-Xmx4G`. Konfigurasi tidak diubah. Peringatan lain: dukungan Kotlin 2.2.20 akan dihentikan Flutter | Terbukti |
| M-13 | `android:allowBackup` tidak diset (default aktif) | `AndroidManifest.xml` | Token sesi SDK (SharedPreferences, tidak terenkripsi) dan backup lama yang memuat password dapat ikut tersalin. Perlu keputusan pemilik proyek: `allowBackup="false"` juga mematikan backup jadwal lokal | Terbukti (konfigurasi) |
| M-14 | Logout offline tidak mencabut token di server | `auth_service.dart` | Sesi di perangkat terhapus, tetapi refresh token tetap berlaku di server sampai dicabut/kedaluwarsa | Terbukti (perilaku SDK) |
| M-15 | Mockup `docs/tampilan_rancangan/` berbeda dari aplikasi: nama "TemanBicara AAC", mode Pengasuh, kategori kartu lain | desain produk | Diputuskan 2026-12-19: nama tetap InkuSense, mockup jadi referensi; kategori Kebutuhan/Kegiatan/Perasaan. Warna kartu di mockup tidak konsisten antartab (`DATABASE_DESIGN.md` 14.2) | Terbukti |
| M-16 | Transkripsi CaptionKu dapat memuat ucapan orang lain dan disimpan ke akun; kebijakan privasi belum menyebutnya | `captionku_screen.dart`, `privacy_policy_screen.dart` | Privasi pihak ketiga | Terbukti (alur) |
| M-17 | Site URL Supabase masih `http://localhost:3000` dan Redirect URLs kosong, padahal Confirm email aktif | dashboard Auth | Tautan verifikasi email gagal dibuka di HP (akun tetap terverifikasi). **NEEDS USER ACTION** bersama deep link (M-08) | Terbukti (dashboard) |
| M-18 | Koneksi MCP read-only untuk AI memakai role yang melewati RLS | konfigurasi Claude Code | Dapat membaca semua data, termasuk data anak di masa depan. Saat ini database kosong. **Diputuskan 2026-12-19:** koneksi ke Singapore dilepas sebelum ada data asli (keputusan 20). **NEEDS USER ACTION** saat itu tiba | Terbukti (Q24, cek sesi) |
| M-19 | ✅ RESOLVED (03C-2, 2026-12-19). Sebelumnya: Security Advisor resmi dan daftar schema yang diekspos belum dicek | dashboard Supabase | `get_advisors` tidak tersedia di MCP uji, jadi dulu hanya ada pemeriksaan pengganti lewat SQL (H-01). Setelah 03C-2, pemilik project melaporkan hasil Security Advisor Singapore sama dengan Mumbai: yang diharapkan hanya 0028/0029 untuk `create_child_profile` (disengaja) dan `rls_auto_enable` (bawaan), I-05. Ditutup atas permintaan pemilik project | Dilaporkan pemilik project, tidak diverifikasi langsung oleh AI |
| M-20 | `service_role` hanya punya TRUNCATE, REFERENCES, TRIGGER, MAINTAIN di 16 tabel aplikasi. Tidak ada SELECT/INSERT/UPDATE/DELETE, tidak ada USAGE schema `private`, tidak bisa menjalankan RPC, dan tidak punya hak pada 3 sequence | project uji (terbukti 2026-12-19); Singapore diperkirakan sama setelah 03C-2 | Penyebab: hak bawaan tabel baru di project ini (sama dengan temuan Q11) dan migration tidak memberi hak ke `service_role`. Edge Function 03C-5 yang memakai `service_role` akan ditolak (42501) bila membaca/menulis tabel; `auth.admin.deleteUser` diperkirakan tetap jalan lewat trigger. TRUNCATE untuk `service_role` tidak diperlukan. Putuskan di 03C-5: beri hak seperlunya, dan pertimbangkan mencabut TRUNCATE/TRIGGER/REFERENCES/MAINTAIN lewat migration baru | Terbukti (hak); dampak ke Edge Function: Dugaan |
| M-21 | SimbolKu masih membaca `simbolku_data`, yang tidak ada di skema baru (diganti `communication_cards` + kategori) | `services/simbolku_service.dart` | Di project Singapore permintaan ini gagal dan papan hanya memakai cache lokal (kosong pada instalasi baru). Sengaja tidak diubah di 03C-4a (batasan: papan SimbolKu tidak disentuh); dikerjakan bersama konten 03C-3 dan papan | Terbukti (skema vs kode) |
| M-22 | Alur 03C-4a belum diuji terhadap server asli | `child_profile_service.dart`, `riwayat_service.dart` | Test memakai SDK asli dengan server HTTP palsu. Belum terbukti di perangkat: RPC `create_child_profile`, upsert `ignoreDuplicates` dengan hak kolom INSERT dan RLS, DELETE yang mengembalikan baris, dan PATCH `profiles`. Uji manual di HP diperlukan (langkah di `DEVELOPMENT_LOG.md`) | Dugaan |
| M-23 | ✅ RESOLVED di kode (2026-12-19), belum diuji di perangkat. Sebelumnya: IsyaratKu mendeteksi tangan tetapi huruf selalu "-" dan inferensi 0 µs | `pubspec.yaml`, `gesture_recognition_service.dart`, `isyaratku_provider.dart` | Penyebab: `pubspec.yaml` hanya mendaftarkan `assets/ml/`, padahal entri folder tidak menyertakan isi subfolder `Sibi/` dan `Bisindo/`, jadi model, label, dan scaler tidak ikut ter-bundle. `processLandmarks` lalu keluar diam-diam. Perbaikan: 6 file didaftarkan satu per satu (`.tflite`, label, scaler untuk SIBI dan BISINDO); `hand_landmarker.task` di `assets/ml/` tidak didaftarkan karena plugin memakai salinan di aset Android-nya sendiri. Bila model gagal dimuat, layar menampilkan pesan dan tombol "Coba lagi". Pemuatan model berurutan dan mode terakhir yang menang. Provider tidak memberi tahu listener setelah di-dispose | Terbukti (test aset dan provider) |
| M-11 | Aksesibilitas minim | seluruh UI | Hanya sedikit `Semantics`/`tooltip`; belum diuji TalkBack/ukuran font | Dugaan (perlu audit khusus) |

## LOW

| ID | Masalah | Lokasi |
|---|---|---|
| L-01 | Ikon "logout" di Home sebenarnya menutup aplikasi | `home_screen.dart:141-144` |
| L-02 | Salah ketik "InkluSense" | `home_screen.dart:225` |
| L-03 | Avatar URL (mis. akun Google) dimuat dengan `Image.asset` sehingga jatuh ke ikon default | `home_screen.dart:156` |
| L-04 | `AudioRecorder` tidak di-dispose; listener `onPlayerComplete` menumpuk | `jadwalku_screen.dart` |
| L-05 | Tidak ada penanganan lifecycle kamera; teks status debug tampil di preview | `camera_preview_box.dart` |
| L-06 | Kode tidak terpakai: `LocalDbService`, `ActivityModel`, `UserProfileModel` (kolom `nama` ≠ `full_name`). `WelcomeProfileScreen` dipakai lagi sejak 03C-4a sebagai layar buat profil anak | `services/`, `models/` — **jangan dihapus tanpa persetujuan** |
| L-09 | Password di-`trim()` sebelum dikirim (perilaku lama, dipertahankan agar akun yang ada tetap bisa masuk) | layar login, register, keamanan |
| L-08 | Heap dump `*.hprof` (± 1,4 GB) tidak di-ignore Git bila Gradle kehabisan memori | `.gitignore` |
| L-07 | 51 info `deprecated_member_use` (sebagian besar `withOpacity`, 4 opsi STT, `anonKey`, `ringStream`). Turun dari 57 karena layar yang ditulis ulang di 03C-4a memakai `withValues`. Info saja sudah membuat `flutter analyze` keluar dengan kode 1 dan tampil seperti error. `flutter analyze --no-fatal-infos` keluar dengan kode 0 | `flutter analyze` |
| L-11 | Dua salinan `hand_landmarker.task` (± 7,5 MB per file) di `assets/ml/Sibi/` dan `assets/ml/Bisindo/` tidak dipakai kode dan sejak perbaikan M-23 tidak ikut ter-bundle. Plugin memakai `plugins/hand_landmarker/android/src/main/assets/hand_landmarker.task`. Hanya menambah ukuran repo — **jangan dihapus tanpa persetujuan** | `assets/ml/` |
| L-10 | Versi migration di project uji adalah waktu penerapan (`20261219032932` … `20261219083154`), bukan nama file (`20261219000100` … `20261219001000`), karena diterapkan lewat MCP `apply_migration`. Project Singapore diterapkan lewat Supabase CLI (03C-2), sehingga versinya mengikuti nama file. Bila CLI dipakai di project uji, riwayatnya diselaraskan dulu (`supabase/README.md`) | project uji |

## INFORMATIONAL

- I-01: Pemindaian pola secret pada riwayat Git (2 commit) tidak menemukan kecocokan. Ini pemindaian berbasis pola, bukan jaminan.
- I-02: `.gitignore` sudah mencakup `.env*`, keystore, dan `key.properties`.
- I-03: Banyak dependency punya versi mayor lebih baru. **Jangan upgrade massal.**
- I-04: `CLAUDE.md` (belum di-track Git) ada di root pada awal audit, tetapi sudah tidak ada saat audit selesai. Bukan dihapus oleh perintah audit; penyebabnya UNKNOWN.
- I-05: Function SECURITY DEFINER yang bisa dijalankan klien (lint 0028/0029):
  - `public.create_child_profile`: hanya `authenticated`, dan disengaja. Function ini menolak tamu dan membatasi 10 anak milik; diuji di 10h, 11b, 15c, dan 19.
  - `public.rls_auto_enable`: bawaan Supabase, sudah ada sebelum migration, dipakai event trigger `ensure_rls`. Fungsi ini mengembalikan `event_trigger`, sehingga tidak bisa dipanggil langsung. Tidak diubah.
