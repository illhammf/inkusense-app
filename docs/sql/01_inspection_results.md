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

## 2. Query SQL — dijalankan 2026-12-19

**Koneksi:** MCP `supabase-inkusense-ro`, dikonfigurasi `project_ref=xiuxpanpxzmzljlggmeh` dan `read_only=true`. Cek sesi: `current_user = supabase_read_only_user`, `transaction_read_only = on`, `rolbypassrls = true`. Karena role ini melewati RLS, angka nol di Q16, Q17, Q20, dan Q21 berarti **benar-benar kosong**, bukan tersaring RLS. Operator `!~` di file utuh (17 kemunculan, tidak ada `! ~`). Q01–Q25 dijalankan satu per satu; **tidak ada yang error**. Tidak ada data pribadi atau secret yang diambil.

| Query | Hasil |
|---|---|
| Q01 | `app_tables` 0, `app_views` 0, `app_policies` 0, `app_functions` 1 (SECURITY DEFINER), trigger di `auth.users` 0, bucket 0, policy Storage 0, event trigger 7, extension 5 |
| Q02 | PostgreSQL 17.12, zona waktu server UTC |
| Q03 | Schema: `auth` (27 tabel), `extensions` (2 view), `graphql`, `graphql_public`, `pgbouncer`, `public` (kosong), `realtime` (3), `storage` (10), `vault` (1 tabel, 1 view). Tidak ada schema buatan pengguna lain |
| Q04, Q05, Q06, Q08, Q09, Q10 | Kosong: tidak ada tabel, kolom, constraint, index, policy, atau hak tabel di schema aplikasi |
| Q07 | FK ke `auth.users` hanya dari tabel internal `auth` (cascade; `scim_users` set null). **Tidak ada dari `storage`** |
| Q11 | Tabel baru di `public` yang dibuat `postgres`: `anon` dan `authenticated` otomatis mendapat TRUNCATE, REFERENCES, TRIGGER, MAINTAIN (tanpa SELECT/INSERT/UPDATE/DELETE, sesuai "auto-expose mati"). Tabel yang dibuat `supabase_admin` di `public` mendapat hak penuh. Function: tidak ada pengaturan global, jadi PUBLIC otomatis boleh EXECUTE |
| Q12 | 1 function: `public.rls_auto_enable()` (bagian 3) |
| Q13 | Hanya trigger internal Storage (`storage.buckets`, `storage.objects`). Tidak ada trigger di `auth` atau `public` |
| Q14 | 7 event trigger: `ensure_rls` → `rls_auto_enable`; `issue_graphql_placeholder`, `issue_pg_cron_access`, `issue_pg_graphql_access`, `issue_pg_net_access`, `pgrst_ddl_watch`, `pgrst_drop_watch` (bawaan Supabase) |
| Q15 | `pg_stat_statements` 1.11, `pgcrypto` 1.3, `plpgsql` 1.0, `supabase_vault` 0.3.2, `uuid-ossp` 1.1. Tidak ada `pg_graphql`, `pg_net`, `pg_cron` |
| Q16, Q17, Q18 | Kosong: tidak ada bucket, file, atau policy Storage |
| Q19 | Migration Auth terbaru `20261116120000` |
| Q20 | 0 akun (0 tamu, 0 belum konfirmasi, 0 terhapus). Kolom `is_anonymous` ada |
| Q21 | Kosong: belum ada identitas login |
| Q22 | Kosong: exposed schemas tidak diatur lewat konfigurasi role (lihat dashboard) |
| Q23 | Kosong: tidak ada tabel Realtime |
| Q24 | Role standar Supabase; tidak ada role buatan sendiri |
| Q25 | `graphql_public.graphql` dan `public.rls_auto_enable` (bagian 3) |

## 3. Function di schema yang diekspos

Dibuktikan lewat Q12, Q14, Q25, dan pembacaan isi kedua function (tidak memuat secret).

| Function | Asal | Fungsi | Aman? |
|---|---|---|---|
| `public.rls_auto_enable()` | Fitur **RLS otomatis** Supabase. Dipanggil event trigger `ensure_rls` setiap `CREATE TABLE` | Menjalankan `enable row level security` pada tabel baru di schema `public` | **Ya.** Tipe kembaliannya `event_trigger`, sehingga PostgreSQL menolak pemanggilan langsung. Hak EXECUTE untuk PUBLIC tidak bisa disalahgunakan. `search_path` dikunci ke `pg_catalog`. Jangan dihapus |
| `graphql_public.graphql(...)` | Placeholder bawaan Supabase karena `pg_graphql` **tidak terpasang** (dibuat ulang oleh event trigger `issue_graphql_placeholder`) | Hanya mengembalikan pesan error "pg_graphql extension is not enabled" | **Ya.** Tidak membaca data apa pun. Jangan dihapus |

Dugaan sebelumnya (function milik `pg_graphql`) **keliru sebagian**: extension itu tidak terpasang. Function yang dimaksud dashboard kemungkinan besar `rls_auto_enable`, karena hanya function itu yang ada di `public`.

## 4. Dampak terhadap desain (`DATABASE_DESIGN.md` bagian 13)

| ID | Sebelum | Sesudah inspeksi |
|---|---|---|
| V-07 | ASUMSI | **Terbukti aman**: Storage tidak menghalangi penghapusan akun |
| V-11 | KOREKSI | Belum ada akun, jadi backfill saat ini tidak memindahkan apa pun. Pernyataan backfill tetap disertakan agar aman bila akun dibuat sebelum migration |
| V-13 | ASUMSI | Kolom `is_anonymous` ada. Klaim JWT tetap diuji saat Anonymous sign-ins diaktifkan |
| V-18 | ASUMSI | **Terbukti sebagian**: tabel baru tidak terbuka untuk SELECT/INSERT/UPDATE/DELETE, tetapi mendapat TRUNCATE/REFERENCES/TRIGGER/MAINTAIN. Migration wajib `revoke all ... from anon, authenticated` lalu grant seperlunya. Migration harus dijalankan sebagai `postgres`, bukan `supabase_admin` |
| V-19 | ASUMSI | Schema `private` belum ada. Dashboard: 2 schema diekspos; nama yang paling mungkin `public` dan `graphql_public` (perlu dipastikan di dashboard) |
| Baru | — | Function baru otomatis bisa dijalankan PUBLIC: setiap function di migration wajib `revoke execute ... from public, anon` |
| Baru | — | RLS otomatis aktif untuk tabel baru di `public`; migration tetap menulis `enable row level security` secara eksplisit |
| 13.7 | Asumsi | **Terbukti**: `public` kosong, tidak ada sisa function/trigger/policy/bucket, tidak ada tabel lama di schema lain |
