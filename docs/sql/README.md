# Panduan menjalankan inspeksi database

File: `00_database_introspection.sql` (25 query, Q01–Q25). Semuanya hanya membaca katalog database; tidak ada yang mengubah apa pun.

**Jangan pernah membagikan:** password database, Secret key / `service_role`, JWT secret, connection string, atau isi Vault. Query ini tidak memerlukan satu pun dari itu.

## 1. Buka SQL Editor

1. Masuk ke dashboard Supabase, pilih project InkuSense.
2. Menu kiri: **SQL Editor** → **New query**.

## 2. Jalankan query

1. Salin isi `00_database_introspection.sql` ke editor.
2. **Blok satu query** (dari baris komentar `-- Qxx` sampai titik koma), lalu klik **Run** (atau Ctrl+Enter). Bila ada teks yang diblok, hanya teks itu yang dijalankan.
3. Ulangi untuk Q01 sampai Q25.

Mengapa satu per satu: bila semua dijalankan sekaligus, SQL Editor biasanya hanya menampilkan hasil query terakhir.

Bila Supabase menampilkan peringatan **"destructive operation"** atau meminta konfirmasi, **batalkan**. Query ini tidak seharusnya memicu peringatan itu.

Bila satu query error (misalnya kolom tidak ada di versi project Anda), salin pesan errornya dan lanjutkan ke query berikutnya.

## 3. Membaca hasil

| Query | Yang dilihat |
|---|---|
| Q01 | Ringkasan. Semua `app_*` = 0 berarti schema aplikasi benar-benar kosong |
| Q03 | Semua schema, termasuk yang tidak tampil di Table Editor |
| Q04, Q10 | Tabel dengan `rls_enabled = false` dan hak `anon` = berisiko terbuka |
| Q07 | Apa yang ikut terhapus atau menghalangi saat akun dihapus |
| Q11 | Apakah tabel baru otomatis bisa diakses `anon`/`authenticated` |
| Q12 | Fungsi buatan sendiri; `body_mentions_possible_secret = true` perlu diperhatikan |
| Q25 | Semua fungsi di schema yang diekspos, termasuk milik extension |
| Q13 | Trigger, terutama pada `auth.users` |
| Q16–Q18 | Storage |
| Q19–Q21 | Auth (jumlah saja) |

Hasil kosong ("No rows returned") juga informasi penting. Catat sebagai "kosong".

## 4. Menyalin hasil

Di atas tabel hasil biasanya ada menu ekspor/salin (misalnya salin sebagai Markdown/CSV atau unduh CSV). Bila tidak ada, blok sel hasil lalu salin.

Kumpulkan dalam satu file teks dengan format:

```text
### Q01
<hasil>

### Q02
<hasil atau "kosong" atau pesan error>
```

Sebelum mengirim, periksa sekilas: tidak boleh ada email, nama orang, token, atau string panjang yang diawali `eyJ` atau `sb_secret_`. Query ini tidak dirancang mengambilnya; bila tetap muncul, hapus baris itu dan beri tahu saya query mana.

## 5. Yang tidak terlihat lewat SQL

Pengaturan berikut ada di dashboard, bukan di database. Cukup tuliskan nilainya (atau kirim tangkapan layar **tanpa** field secret):

| Lokasi dashboard | Yang dicatat |
|---|---|
| Authentication → Sign In / Providers | Email aktif? Confirm email aktif? Anonymous sign-ins aktif? Google aktif? (jangan tampilkan Client Secret) |
| Authentication → URL Configuration | Site URL dan Redirect URLs |
| Settings → API (Data API) | Exposed schemas |
| Settings → Billing / Add-ons | Paket (Free/Pro) dan backup |

## 6. Menyerahkan hasil

Kirim file teks hasil Q01–Q25 dan catatan bagian 5 di chat. Hasil ini dipakai untuk memastikan desain di `docs/DATABASE_DESIGN.md` bagian 13 dan menyusun migration pada tahap berikutnya.
