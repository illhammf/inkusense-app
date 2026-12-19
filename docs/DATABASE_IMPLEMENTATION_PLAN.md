# InkuSense — Rencana Implementasi Database (Tahap 03C)

Terakhir diperbarui: 2026-12-19 (Tahap 03C-1 lanjutan). **03C-1 selesai di project uji Mumbai:** 9 migration dan seed diterapkan; uji 165 dari 165 lulus (Storage dan Edge Function BELUM DIUJI). Project Singapore belum disentuh. Langkah berikutnya, 03C-2, menunggu persetujuan. Penomoran: 03A desain, 03B inspeksi read-only, 03C implementasi.

## Langkah 0 — Pemeriksaan database (Tahap 03B, read-only)

Query: `docs/sql/00_database_introspection.sql` (Q01–Q25). **Selesai 2026-12-19** lewat koneksi read-only; hasil di `docs/sql/01_inspection_results.md`. Database kosong; tidak ada objek lama yang perlu dipertahankan atau dihapus.

## Tahapan

| Tahap | Isi | Selesai bila |
|---|---|---|
| 03C-1 | Buat `supabase/migrations/` di repository: identitas, anak, kartu, jadwal, RLS, fungsi, trigger; seed konten global; uji RLS | Migration berjalan dari database kosong di project uji `kmjxxwxkfptksjvnqtjm` (hanya lewat MCP `supabase-inkusense-test`), seed berhasil, dan skenario RLS 1–11, 13–20 lulus (12 dan bagian Edge Function di 14 BELUM DIUJI); termasuk backfill `profiles` (V-11). **Status: SELESAI 2026-12-19** (`DATABASE_RLS_MATRIX.md` bagian 6) |
| 03C-2 | Terapkan ke project utama **setelah disetujui**, hanya lewat Supabase CLI agar versi migration sama dengan nama file (keputusan 25) | Hasil Langkah 0 sesudahnya cocok dengan migration; uji ulang dengan dua akun |
| 03C-3 | Konten: seed kategori, kartu, pembuka, ungkapan (`DATABASE_SEED_PLAN.md`), `ingatku_data`, tutorial, kamus; bucket `content`; operator pertama | Skenario 8–10 lulus; konten tampil di perangkat |
| 03C-4 | Sesuaikan aplikasi (tabel di bawah) | Test lulus; register → buat profil anak → simpan riwayat → tampil, diuji di perangkat |
| 03C-5 | Edge Function `delete-account` | Skenario 14 lulus; akun uji terhapus tanpa data yatim |
| v2 | Undangan pendamping, pengaturan kartu per anak, susunan kartu per kalimat, jadwal di Riwayat, bucket `child-media` | Mengikuti tahap fiturnya |

Aturan migration: satu file per perubahan; tidak mengedit migration yang sudah diterapkan (sembilan file 03C-1 sudah diterapkan di project uji, jadi perubahan skema berikutnya dibuat sebagai file baru); setiap tabel dibuat bersama RLS-nya dalam file yang sama; dijalankan sebagai `postgres`; setiap tabel `revoke all ... from anon, authenticated` dan setiap function `revoke execute ... from public, anon` sebelum grant eksplisit (hasil Q11).

Urutan dalam 03C-1 (satu file per langkah, `supabase/migrations/20261219000100` … `000900`): schema `private` → `profiles` + `handle_new_user` + `app_operators` → `child_profiles` (tanpa `birth_year`, V-23), `child_caregivers` (satu owner, V-01) + RPC → `kontak_pendamping` → konten (`card_categories`, `communication_cards`, `card_category_links`, `starter_sequences`, tabel referensi) → `schedules`, `schedule_completions` → `communication_events`, `quiz_attempts` → `purge_owned_children` (V-06) → backfill `profiles`. Cara menerapkan dan menguji: `supabase/README.md`.

## Perubahan aplikasi yang diperlukan (03C-4)

| File | Perubahan |
|---|---|
| `services/riwayat_service.dart` | Baca/tulis `communication_events` dan `quiz_attempts` berdasarkan `child_id`; hapus batas 50; hapus cabang `riwayat_aktivitas` |
| `features/isyaratku/providers/isyaratku_provider.dart` | Simpan lewat `RiwayatService` (tidak menulis tabel langsung) |
| `features/ingatku/.../result_screen.dart` | Kirim skor sebagai angka, bukan diurai dari teks (M-05) |
| `services/simbolku_service.dart`, `models/simbol_model.dart` | Baca `communication_cards` + kategori; URL gambar dari path Storage |
| `services/profile_service.dart` | Tidak mengirim `email`; update tidak memanggil bila tak ada kolom DB; hapus akun lewat Edge Function |
| Baru: service profil anak | Pilih/buat anak aktif (dapat memakai `WelcomeProfileScreen`) |
| `screens/jadwalku_screen.dart`, `services/jadwal_service.dart` | Hentikan log "Menambah Jadwal"; simpan jadwal ke `schedules` per anak dengan cache lokal; `hiddenDates` → `schedule_completions`; pemetaan lokal jadwal → ID alarm (sekaligus H-03). Fungsi nada, rekaman, dan alarm tetap |
| `pages/simbolku_page.dart`, `models/simbol_model.dart` | Kategori Kebutuhan/Kegiatan/Perasaan; kartu lintas kategori; warna dari `color_role`; strip kalimat dengan pembuka. Pembuka bisa dihapus dan tidak boleh dobel bila anak memilih saya/mau/merasa sendiri (`DATABASE_DESIGN.md` 14.4, keputusan 24) |

Desain UI tidak diubah selain alur membuat/memilih profil anak, yang perlu disetujui lebih dulu.

## Rollback

Project Singapore masih kosong. Project uji Mumbai berisi skema dan seed, tanpa data asli. Sebelum ada data asli, kesalahan skema diperbaiki dengan migration baru atau dengan membuat ulang project uji. Setelah ada data asli, setiap migration destruktif butuh ekspor data dan persetujuan eksplisit.

## Yang dibutuhkan dari pemilik project

1. Persetujuan atau koreksi desain.
2. Jawaban keputusan bagian 12.
3. Hasil Langkah 0.
4. Izin eksplisit sebelum apa pun diterapkan ke Supabase.
5. Sumber gambar dan teks konten awal beserta lisensinya.
