# Hasil inspeksi database

Project yang dipakai aplikasi: **`xiuxpanpxzmzljlggmeh`** (Singapore). Project bernama `inkusense` (Mumbai) **tidak** dipakai aplikasi dan tidak disentuh.

## 1. Dashboard — dicek pemilik project, 2026-12-19

| Pengaturan | Nilai | Dampak bagi aplikasi |
|---|---|---|
| Region | ap-southeast-1 (Singapore), Nano | Sesuai; data disimpan di luar Indonesia (risiko 2 di `DATABASE_DESIGN.md`) |
| Paket | Free (dari tangkapan layar) | Project dapat dijeda bila lama tidak aktif |
| Backup | "No backups" (dari tangkapan layar) | Simpan migration di Git; ekspor data penting secara manual |
| Migration | "No migrations" (dari tangkapan layar) | Sesuai dugaan |
| Email provider | Aktif | Login/register email dapat diuji |
| Confirm email | Aktif | Register tidak langsung masuk; aplikasi kembali ke Login dengan pesan verifikasi |
| Anonymous sign-ins | **Mati** | Tombol tamu gagal dengan pesan ramah (dipetakan di Tahap 02). Sesuai keputusan 7 bila tamu ingin dipakai: aktifkan dulu |
| Google | **Mati** | Tombol Google gagal lebih awal karena `GOOGLE_WEB_CLIENT_ID` kosong |
| Site URL | `http://localhost:3000` | Tautan verifikasi email akan diarahkan ke localhost. Akun tetap terverifikasi oleh Supabase, tetapi halaman tujuan di HP gagal dibuka. Perlu halaman/deep link (M-08) |
| Redirect URLs | Kosong | Sama |
| Exposed schemas | 2 schema (nama belum dicatat) | Cocokkan dengan Q22/Q25 |
| Auto-expose tabel baru | Mati | Tabel baru tidak otomatis bisa diakses Data API; migration tetap menulis grant eksplisit (V-18) |
| Function di schema yang diekspos | 1, aksesnya tidak dibuka | Lihat bagian 3 |

## 2. Query SQL (Q01–Q25)

**Belum dijalankan.** Konektor Supabase di sesi Claude punya akses tulis, sehingga tidak dipakai sesuai instruksi pemilik project. Jalankan manual lewat SQL Editor (`README.md`).

## 3. Function di schema yang diekspos

**Belum terbukti.** Dugaan paling mungkin: kedua schema yang diekspos adalah `public` dan `graphql_public` (bawaan Supabase), dan function-nya `graphql_public.graphql` milik extension `pg_graphql`, yaitu pintu GraphQL bawaan Supabase, bukan buatan siapa pun di project ini. Bila begitu, function itu aman dibiarkan dan tidak boleh dihapus.

Q12 **tidak** dapat membuktikannya, karena Q12 sengaja mengecualikan schema `graphql_public` dan fungsi milik extension. Q14 hanya menampilkan event trigger; `pg_graphql` biasanya memasang event trigger `issue_graphql_placeholder` dan `issue_pg_graphql_access`, sehingga Q14 hanya menjadi bukti tidak langsung.

Q25 ditambahkan untuk membuktikan langsung. Hasil yang mendukung dugaan: `schema = graphql_public`, `name = graphql`, `from_extension = pg_graphql`.

Hasil yang perlu diperiksa lebih lanjut:
- `from_extension` kosong (function buatan tangan);
- `security_definer = true`;
- `anon_can_execute = true` pada function yang bukan milik extension.
