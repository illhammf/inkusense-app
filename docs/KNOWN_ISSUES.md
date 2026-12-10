# InkuSense — Known Issues

Terakhir diperbarui: 2026-12-10 (Tahap 00). Semua berstatus **OPEN**; belum ada yang diperbaiki.

**Keyakinan:**
- **Terbukti** = terlihat langsung di source/konfigurasi/output tool (belum tentu direproduksi di perangkat).
- **Dugaan** = perlu pengujian atau akses server untuk dipastikan.

## CRITICAL

### C-01 — Konfigurasi Supabase tidak akan pernah termuat
- **Lokasi:** `pubspec.yaml:66-69`, `lib/main.dart:38`
- **Penyebab:** `.env` tidak terdaftar di `flutter.assets`; `flutter_dotenv` 5.2.1 membaca file lewat `rootBundle` (asset bundle). `isOptional: true` membuat kegagalan senyap.
- **Dampak:** Login, register, dan seluruh fitur setelah login tidak dapat dipakai, **walaupun `.env` sudah dibuat**. Saat ini `.env` juga tidak ada.
- **Keyakinan:** Terbukti (source package diperiksa).
- **Rekomendasi:** daftarkan `.env` di assets dan buat `.env.example` tanpa nilai (catatan: build gagal bila `.env` tidak ada). Alternatif: `--dart-define-from-file`. Hanya pakai anon/publishable key.

### C-02 — Password disimpan sebagai teks biasa dan terisi ulang setelah logout
- **Lokasi:** `lib/screens/auth/login_screen.dart:28-40, 72-74`
- **Penyebab:** `saved_password` ditulis ke SharedPreferences; tidak dihapus saat logout; `android:allowBackup` tidak diset (default aktif, sehingga data dapat ikut backup).
- **Dampak:** Siapa pun yang memegang perangkat dapat masuk lagi setelah logout; password dapat terbaca dari data aplikasi/backup.
- **Keyakinan:** Terbukti.
- **Rekomendasi:** hapus penyimpanan password (session Supabase sudah persisten) dan hapus nilai lama saat aplikasi dibuka; pertimbangkan `allowBackup="false"`.

## HIGH

### H-01 — Skema database dan RLS tidak ada di repository
- **Lokasi:** repository (tidak ada `.sql`/`supabase/`)
- **Dampak:** Backend tidak dapat direproduksi; isolasi data antar pengguna tidak dapat diverifikasi. `updateKontakPendamping`, `deleteKontakPendamping`, dan `deleteRiwayat` memfilter hanya `id`, jadi keamanannya sepenuhnya bergantung RLS.
- **Keyakinan:** Ketiadaan skema terbukti; kondisi RLS di server UNKNOWN.
- **Rekomendasi:** ekspor skema project lama (bila ada) atau rancang migration; aktifkan RLS dan uji dengan dua akun. Status: **NEEDS IMPLEMENTATION**.

### H-02 — "Berhasil disimpan" tampil walaupun tidak tersimpan
- **Lokasi:** `lib/services/riwayat_service.dart:71, 139-142`; pemanggil: `ekspresiku_screen.dart` (`_onSimpan`), `captionku_screen.dart` (`_onSimpan`), `result_screen.dart:123-132`
- **Penyebab:** `addRiwayat` mengembalikan `null` untuk tamu atau saat error; pemanggil tidak memeriksa hasil.
- **Dampak:** Pengguna percaya data tersimpan; data penelitian bisa hilang tanpa jejak.
- **Keyakinan:** Terbukti.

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

### H-05 — Hapus akun dapat menghapus sebagian data lalu gagal
- **Lokasi:** `lib/services/profile_service.dart:209-224`
- **Penyebab:** kontak pendamping dihapus lebih dulu, lalu RPC `delete_user_account` (keberadaannya UNKNOWN). Bila gagal: logout global dan pesan error. Riwayat dan profil tidak disentuh klien.
- **Dampak:** Data hilang sebagian, akun tetap ada. Play Store mewajibkan penghapusan akun yang berfungsi.
- **Keyakinan:** Alur terbukti.
- **Rekomendasi:** pindahkan seluruh penghapusan ke satu RPC/Edge Function transaksional.

### H-06 — Mode offline tidak berfungsi (laten) dan konten tidak tersedia offline
- **Lokasi:** `profile_service.dart:12`, `riwayat_service.dart`, `simbolku_service.dart`, `tutorial_isyarat_service.dart` (`Supabase.instance` di field initializer); `jadwalku_screen.dart:379`
- **Penyebab:** `Supabase.instance` diakses sebelum inisialisasi akan error; SimbolKu, penyimpanan jadwal, tutorial isyarat, riwayat, dan profil akan crash. Konten SimbolKu/IngatKu hanya dari database.
- **Dampak:** **Saat ini laten**, karena tanpa backend Home tidak dapat dicapai. Akan muncul begitu akses offline ditambahkan. Papan komunikasi AAC kosong pada instalasi tanpa jaringan.
- **Keyakinan:** Terbukti secara statis; belum direproduksi.

### H-07 — Tidak ada peran caregiver/operator maupun pengelolaan konten
- **Dampak:** Arahan dosen #8 dan #9 belum terpenuhi; konten sama untuk semua anak dan hanya bisa diubah lewat dashboard. "Kontak Pendamping" hanyalah daftar kontak.
- **Keyakinan:** Terbukti. Status: **NEEDS IMPLEMENTATION**.

### H-08 — Tidak ada automated test dan CI
- **Dampak:** Regresi tidak terdeteksi saat memperbaiki bug.
- **Keyakinan:** Terbukti (tidak ada folder `test/`).

### H-09 — Belum siap Play Store
- **Lokasi:** `android/app/build.gradle.kts:38`, `AndroidManifest.xml`, `proguard-rules.pro`
- **Rincian:** `targetSdk = 33` di bawah syarat Play (minimal 35 sejak Agustus 2025; cek syarat terbaru sebelum rilis). `USE_EXACT_ALARM` dan `USE_FULL_SCREEN_INTENT` dibatasi kebijakan Play. `-ignorewarnings` dapat menyembunyikan class yang hilang pada build release.
- **Keyakinan:** Nilai terbukti; hasil review Play = dugaan.

## MEDIUM

| ID | Masalah | Lokasi | Dampak / catatan | Keyakinan |
|---|---|---|---|---|
| M-01 | Grid belum 3×3 | `pages/simbolku_page.dart:292` (2 kolom), kuis IngatKu (2 kolom) | Arahan dosen #4 belum terpenuhi; hanya menu Home yang 3 kolom | Terbukti |
| M-02 | "Hari Ini Saja" tidak dipersistenkan | `jadwalku_screen.dart:763-781` | Jadwal muncul lagi setelah layar dibuka ulang (`saveSchedules` tidak dipanggil) | Terbukti |
| M-03 | Riwayat dibatasi 50 per fitur, sisanya dihapus permanen | `riwayat_service.dart:197-221` | Kehilangan data; bertentangan dengan kebutuhan penelitian | Terbukti |
| M-04 | Error ditelan; satu tabel gagal mengosongkan seluruh riwayat | `riwayat_service.dart` (`getAllRiwayat`), `profile_service.dart` | Error tampak sebagai "belum ada data" | Terbukti |
| M-05 | Riwayat kuis: `total_questions = 0`, skor diambil dengan regex dari teks UI | `riwayat_service.dart` (`case 'IngatKu'`) | Data tidak valid untuk analisis | Terbukti |
| M-06 | Data lokal tidak dipisah per akun dan tidak dibersihkan saat logout | `jadwal_service.dart`, cache lain | Jadwal anak A terlihat akun B | Terbukti |
| M-07 | Aturan tamu tidak konsisten | `jadwalku_screen.dart` (jadwal massal tanpa cek), `isyaratku_provider.dart:322` (tulis langsung, melewati cek tamu & batas) | Perilaku berbeda antar fitur | Terbukti |
| M-08 | Alur auth belum lengkap | `auth_service.dart`, layar auth | Tanpa reset password, listener session, deep link verifikasi; Google Sign-In & anonymous butuh konfigurasi server | Terbukti (kode); konfigurasi UNKNOWN |
| M-09 | Post-processor BISINDO nonaktif; akurasi model tidak terdokumentasi | `isyaratku_provider.dart:218-225` | Hasil BISINDO bisa tidak stabil | Terbukti (nonaktif); akurasi UNKNOWN |
| M-10 | Klaim privasi "100% lokal, suara tidak dikirim" perlu diverifikasi | `privacy_policy_screen.dart`, CaptionKu | `speech_to_text` memakai recognizer Android yang dapat memproses di server penyedia | Dugaan |
| M-11 | Aksesibilitas minim | seluruh UI | Hanya sedikit `Semantics`/`tooltip`; belum diuji TalkBack/ukuran font | Dugaan (perlu audit khusus) |

## LOW

| ID | Masalah | Lokasi |
|---|---|---|
| L-01 | Ikon "logout" di Home sebenarnya menutup aplikasi | `home_screen.dart:141-144` |
| L-02 | Salah ketik "InkluSense" | `home_screen.dart:225` |
| L-03 | Avatar URL (mis. akun Google) dimuat dengan `Image.asset` sehingga jatuh ke ikon default | `home_screen.dart:156` |
| L-04 | `AudioRecorder` tidak di-dispose; listener `onPlayerComplete` menumpuk | `jadwalku_screen.dart` |
| L-05 | Tidak ada penanganan lifecycle kamera; teks status debug tampil di preview | `camera_preview_box.dart` |
| L-06 | Kode tidak terpakai: `WelcomeProfileScreen`, `LocalDbService`, `ActivityModel`, `UserProfileModel` (kolom `nama` ≠ `full_name`) | `screens/`, `services/`, `models/` — **jangan dihapus tanpa persetujuan** |
| L-07 | 57 info `deprecated_member_use` (51 `withOpacity`, 4 opsi STT, `anonKey`, `ringStream`) | `flutter analyze` |

## INFORMATIONAL

- I-01: Pemindaian pola secret pada riwayat Git (2 commit) tidak menemukan kecocokan. Ini pemindaian berbasis pola, bukan jaminan.
- I-02: `.gitignore` sudah mencakup `.env*`, keystore, dan `key.properties`.
- I-03: Banyak dependency punya versi mayor lebih baru. **Jangan upgrade massal.**
- I-04: `CLAUDE.md` (belum di-track Git) ada di root pada awal audit, tetapi sudah tidak ada saat audit selesai. Bukan dihapus oleh perintah audit; penyebabnya UNKNOWN.
