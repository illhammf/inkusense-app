# InkuSense — Rencana Implementasi Database (Tahap 03B)

Terakhir diperbarui: 2026-12-10. **Belum dimulai.** Prasyarat: desain disetujui dan keputusan di `DATABASE_DESIGN.md` bagian 12 dijawab.

## Langkah 0 — Pemeriksaan database (read-only)

Dijalankan pemilik project di SQL Editor Supabase, hasilnya dibagikan. Hanya `select`; jangan bagikan key atau data pengguna.

```sql
select schemaname, tablename, rowsecurity from pg_tables
  where schemaname not in ('pg_catalog', 'information_schema') order by 1, 2;
select n.nspname, p.proname, p.prosecdef from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private');
select tgname, tgrelid::regclass from pg_trigger
  where not tgisinternal;
select schemaname, tablename, policyname, cmd, roles from pg_policies;
select extname, extversion from pg_extension;
select id, public from storage.buckets;
```

Periksa juga di dashboard: Authentication → Providers, "Confirm email", Anonymous sign-ins; dan paket/backup project. Mengganti nama display project bersifat opsional (project ref dan URL tidak berubah).

## Tahapan

| Tahap | Isi | Selesai bila |
|---|---|---|
| 03B-1 | Buat `supabase/migrations/` di repository: identitas, anak, RLS, fungsi, trigger | Migration berjalan dari database kosong di lingkungan uji (Supabase CLI lokal bila Docker tersedia **[?]**, atau project uji terpisah) dan skenario RLS 1–7, 11, 13 lulus |
| 03B-2 | Terapkan ke project utama **setelah disetujui** | Hasil Langkah 0 sesudahnya cocok dengan migration; uji ulang dengan dua akun |
| 03B-3 | Konten: kategori, kartu, `ingatku_data`, tutorial, kamus; bucket `content`; seed; operator pertama | Skenario 8–10 lulus; konten tampil di perangkat |
| 03B-4 | Sesuaikan aplikasi (tabel di bawah) | Test lulus; register → buat profil anak → simpan riwayat → tampil, diuji di perangkat |
| 03B-5 | Edge Function `delete-account` | Skenario 14 lulus; akun uji terhapus tanpa data yatim |
| v2 | Jadwal + sinkronisasi, undangan pendamping, pengaturan kartu per anak, susunan kartu per kalimat, bucket `child-media` | Mengikuti tahap fiturnya |

Aturan migration: satu file per perubahan; tidak mengedit migration yang sudah diterapkan; setiap tabel dibuat bersama RLS-nya dalam file yang sama; grant ditulis eksplisit.

Urutan dalam 03B-1: schema `private` → `profiles` + `handle_new_user` → `app_operators` → `child_profiles`, `child_caregivers` + RPC + `protect_last_owner` → `kontak_pendamping` → konten → `communication_events`, `quiz_attempts` → `purge_owned_children`.

## Perubahan aplikasi yang diperlukan (03B-4)

| File | Perubahan |
|---|---|
| `services/riwayat_service.dart` | Baca/tulis `communication_events` dan `quiz_attempts` berdasarkan `child_id`; hapus batas 50; hapus cabang `riwayat_aktivitas` |
| `features/isyaratku/providers/isyaratku_provider.dart` | Simpan lewat `RiwayatService` (tidak menulis tabel langsung) |
| `features/ingatku/.../result_screen.dart` | Kirim skor sebagai angka, bukan diurai dari teks (M-05) |
| `services/simbolku_service.dart`, `models/simbol_model.dart` | Baca `communication_cards` + kategori; URL gambar dari path Storage |
| `services/profile_service.dart` | Tidak mengirim `email`; update tidak memanggil bila tak ada kolom DB; hapus akun lewat Edge Function |
| Baru: service profil anak | Pilih/buat anak aktif (dapat memakai `WelcomeProfileScreen`) |
| `screens/jadwalku_screen.dart` | Hentikan log "Menambah Jadwal"; sinkronisasi di v2 |

Desain UI tidak diubah selain alur membuat/memilih profil anak, yang perlu disetujui lebih dulu.

## Rollback

Database masih kosong: sebelum ada data asli, kesalahan skema diperbaiki dengan migration baru atau dengan membuat ulang project uji. Setelah ada data asli, setiap migration destruktif butuh ekspor data dan persetujuan eksplisit.

## Yang dibutuhkan dari pemilik project

1. Persetujuan atau koreksi desain.
2. Jawaban keputusan bagian 12.
3. Hasil Langkah 0.
4. Izin eksplisit sebelum apa pun diterapkan ke Supabase.
5. Sumber gambar dan teks konten awal beserta lisensinya.
