# supabase/ — skema database InkuSense v1

Dibuat di Tahap 03C-1, diperbarui di Tahap 03C-1b (2026-12-19). Desain: `docs/DATABASE_DESIGN.md`, `docs/DATABASE_RLS_MATRIX.md`, `docs/DATABASE_SEED_PLAN.md`.

**Status (2026-12-19):**
- **Project uji Mumbai `kmjxxwxkfptksjvnqtjm`:** sepuluh migration dan seed sudah diterapkan. Uji skenario lulus 176 dari 176; Storage dan Edge Function BELUM DIUJI (`docs/DATABASE_RLS_MATRIX.md` bagian 6).
- **Project Singapore `xiuxpanpxzmzljlggmeh`:** 10 migration dan seed diterapkan lewat Supabase CLI (03C-2, 2026-12-19). Uji RLS lulus 176/176, dan Security Advisor sama dengan Mumbai (dilaporkan pemilik project, tidak diverifikasi langsung oleh AI). Perintah yang dipakai ada di bagian "Persiapan 03C-2" di bawah.

| Path | Isi |
|---|---|
| `migrations/20261219000100_private_schema.sql` | schema `private`, `set_updated_at`, `is_registered` |
| `migrations/20261219000200_identity.sql` | `profiles`, `app_operators`, `is_operator`, trigger akun baru dan upgrade tamu |
| `migrations/20261219000300_children.sql` | `child_profiles`, `child_caregivers`, fungsi pembantu RLS, trigger owner, RPC `create_child_profile` |
| `migrations/20261219000400_kontak_pendamping.sql` | `kontak_pendamping` |
| `migrations/20261219000500_content.sql` | `card_categories`, `communication_cards`, `card_category_links`, `starter_sequences`, `ingatku_data`, `tutorial_isyaratku_data`, `isyaratku_kamus` |
| `migrations/20261219000600_schedules.sql` | `schedules`, `schedule_completions` |
| `migrations/20261219000700_activity.sql` | `communication_events`, `quiz_attempts` |
| `migrations/20261219000800_account_deletion.sql` | trigger `purge_owned_children` di `auth.users` |
| `migrations/20261219000900_backfill_profiles.sql` | backfill `profiles` (V-11) |
| `migrations/20261219001000_integrity_fixes.sql` | 03C-1b: trigger stempel jadwal hanya saat INSERT atau saat `status` diubah; `created_at` riwayat diisi server (INSERT per kolom); `total_questions > 0` (V-29–V-31) |
| `seed.sql` | konten global: 3 kategori, 3 pembuka, 30 kata, 3 ungkapan, tautan, susunan pembuka. Tanpa gambar. Idempoten |
| `verification/rls_scenarios.sql` | uji skenario RLS 1–20. Satu blok `DO`; akun palsu; **selalu rollback** |
| `verification/post_migration_checks.sql` | pemeriksaan grant, RLS, policy, function (read-only). C00 harus 0 baris |
| `verification/seed_checks.sql` | jumlah kartu dan kalimat hasil pembuka per kartu (read-only) |
| `config.jsonc` | konfigurasi Supabase CLI, dibuat `supabase init` 3.7.0 (hanya `project_id` diubah menjadi `inkusense`). Hanya berisi rujukan `env(...)`, tanpa rahasia. Seed: `./seed.sql`. Pengaturan `auth`/`api` di dalamnya untuk stack lokal: **jangan pernah `supabase config push`** |
| `.gitignore` | mengabaikan `.temp/` dan `.branches/` (status CLI, dibuat saat `link`), `.env`, `.env.*`, `functions/.env`, `signing_keys.json` |

## Aturan setiap migration

- Dijalankan sebagai `postgres`.
- Setiap tabel dibuat bersama RLS, policy, constraint, dan index-nya.
- Setiap tabel: `revoke all ... from public, anon, authenticated` (termasuk TRUNCATE, REFERENCES, TRIGGER, MAINTAIN), lalu grant seperlunya, sebagian per kolom.
- Setiap function: `revoke all on function ... from public, anon, authenticated`, lalu `grant execute` hanya ke `authenticated` bila memang dipanggil policy/RPC. Trigger function tidak diberi grant.
- Function SECURITY DEFINER memakai `set search_path = ''` dan nama objek berkualifikasi penuh.
- Role `anon` tidak mendapat hak apa pun. `service_role` tidak diubah: kini hanya TRUNCATE, REFERENCES, TRIGGER, MAINTAIN di 16 tabel, plus BYPASSRLS (`docs/KNOWN_ISSUES.md` M-20, diputuskan di 03C-5).
- Migration lama tidak diedit setelah diterapkan. Perbaikan selalu berupa migration baru (contoh: `20261219001000`).

## Menerapkan dan menguji di database uji (03C-1)

Hanya untuk project uji `kmjxxwxkfptksjvnqtjm` lewat MCP `supabase-inkusense-test`. **Jangan** ke project Singapore `xiuxpanpxzmzljlggmeh`.

1. **Gerbang:** pastikan `project_ref` cocok, schema `public` tidak punya tabel, dan belum ada migration. Bila tidak cocok, berhenti.
2. **Uji kering:**
   - Jalankan sepuluh migration, `seed.sql` (dua kali), `verification/rls_scenarios.sql`, `verification/post_migration_checks.sql`, dan `verification/seed_checks.sql` dalam **satu transaksi yang diakhiri ROLLBACK**.
   - Di dalamnya tidak boleh ada BEGIN, COMMIT, atau ROLLBACK lain. Blok `begin … end` milik PL/pgSQL bukan kontrol transaksi.
   - Setelah rollback, pastikan database kembali kosong.
3. Bila uji kering lulus, terapkan migration berurutan (`apply_migration`, satu per file, **tidak paralel**), lalu jalankan `seed.sql`.
4. Jalankan `seed.sql` sekali lagi. Isi keempat tabel konten harus sama persis (bandingkan md5), tanpa data ganda.
5. Jalankan `verification/rls_scenarios.sql` sebagai satu perintah. Hasilnya ada di pesan error yang diawali `HASIL UJI RLS`. Error itu disengaja agar semua data uji dibatalkan. Hasil yang diharapkan: `176 dari 176 lulus, 2 belum diuji`.
6. Jalankan `verification/post_migration_checks.sql` dan `verification/seed_checks.sql` per query. C00 harus 0 baris; C08 (akun uji tersisa) harus 0.

Bila perintah tulis timeout, **jangan langsung diulang**. Periksa dulu daftar migration dan tabel, karena perintah sebelumnya mungkin sudah berhasil.

## Versi migration: Mumbai lewat MCP, Singapore lewat Supabase CLI

**Project uji Mumbai** diterapkan lewat MCP `apply_migration`. MCP mencatat versi berdasarkan waktu penerapan, bukan nama file:

| Versi di Mumbai | Nama | File |
|---|---|---|
| 20261219032932 | private_schema | `20261219000100_private_schema.sql` |
| 20261219032933 | identity | `20261219000200_identity.sql` |
| 20261219033004 | children | `20261219000300_children.sql` |
| 20261219033014 | kontak_pendamping | `20261219000400_kontak_pendamping.sql` |
| 20261219033057 | content | `20261219000500_content.sql` |
| 20261219033120 | schedules | `20261219000600_schedules.sql` |
| 20261219033157 | activity | `20261219000700_activity.sql` |
| 20261219033211 | account_deletion | `20261219000800_account_deletion.sql` |
| 20261219033215 | backfill_profiles | `20261219000900_backfill_profiles.sql` |
| 20261219083154 | integrity_fixes | `20261219001000_integrity_fixes.sql` |

**Project Singapore nanti hanya diterapkan lewat Supabase CLI (`supabase db push`)**, bukan lewat MCP, supaya versi migration di database sama dengan nama file di folder ini. Langkahnya ada di bagian berikut. Kredensial dimasukkan sendiri oleh pemilik project di terminalnya dan tidak ditulis di repository.

Bila Supabase CLI kelak dipakai di project Mumbai, riwayat migration-nya harus diselaraskan lebih dulu (`supabase migration repair`), atau project uji dibuat ulang dari kosong.

## Persiapan 03C-2: Supabase CLI ke Singapore — SUDAH DIJALANKAN (2026-12-19)

03C-2 sudah dijalankan pemilik project. Bagian ini disimpan sebagai catatan perintah. **Push dan seed berikutnya tetap butuh izin.** Semua perintah dan flag di bawah diambil dari `--help` Supabase CLI 3.7.0 yang terpasang (dibaca 2026-12-19), bukan dari ingatan. Bila versi CLI berubah, baca `--help`-nya lagi sebelum menjalankan.

### CLI yang terpasang

- Lokasi: `~/.local/bin/supabase` milik `ilhamfirmansyah`. `~/.local/bin` sudah ada di PATH lewat `~/.zshrc`.
- Versi: 3.7.0. Sumbernya rilis GitHub `supabase_3.7.0_linux_amd64.tar.gz`, dengan sha256 `d2e87eaf79f96dce47c3fbfb116e0e83afdd8d4bc8c5ef83261d4eb074e6b3c1`, cocok dengan `checksums.txt` rilis tersebut.
- Jalankan sebagai `ilhamfirmansyah`, **bukan root**, dari root repository. Tujuannya agar token login dan `supabase/.temp/` tidak menjadi milik root.

### Yang perlu diketahui dari `--help`

**Target database**
- Target bawaan `db push`, `migration list`, `db query`, dan `db advisors` adalah database **lokal**.
- Untuk project hosted wajib ditulis `--remote` (project yang di-link) atau `--remote=<ref>`. Semua perintah di bawah memakai `--remote=xiuxpanpxzmzljlggmeh` supaya targetnya tertulis jelas.

**Login, password, dan konfirmasi**
- `db push --remote` tanpa `--password` memakai access token hasil login. Token itu membutuhkan izin `database_write`.
- Jangan pakai `--password`/`-p` atau `login --token`, karena nilainya tersimpan di riwayat shell. Bila CLI meminta password database, ketik di prompt.
- Jangan pakai `--yes` atau `SUPABASE_YES`. Biarkan CLI bertanya, dan baca pertanyaannya sebelum menjawab.

**Push, seed, dan config**
- `db push` memperbarui Vault secret dari config sebelum migration, kecuali diberi `--skip-vault`. `config.jsonc` tidak mendeklarasikan Vault (bagian `vault` dikomentari), tetapi `--skip-vault` tetap dipasang.
- `supabase seed` hanya punya subperintah `buckets`. Seed SQL dijalankan lewat `db push --include-seed`, yang membaca `db.seed.sql_paths` di `config.jsonc` (`./seed.sql`).
- Dokumentasi Supabase memperingatkan: *"Never use `--include-seed` on a production database. Seed data is for development and testing."*
  - Seed kita berbeda: isinya konten global aplikasi (kategori, kartu, susunan pembuka), tanpa data pengguna, dan idempoten. Kedua putaran di Mumbai menghasilkan md5 yang sama.
  - Karena peringatan itu, seed dipisah menjadi langkah 6. Langkah ini punya cadangan lewat SQL Editor.
- `config push` mengirim pengaturan yang dideklarasikan `config.jsonc` (misalnya `auth.site_url` = `http://127.0.0.1:3000`) ke project. **Jangan pernah dijalankan.** `config diff` hanya membaca dan boleh dipakai untuk melihat perbedaannya.
- `config validate` tidak menghubungi API dan hanya membaca `.env` bila diberi `--resolve-env`. Jangan pakai `--resolve-env`.

**Hasil link dan login**
- `link` membuat `supabase/.temp/`. Folder ini diabaikan Git oleh `supabase/.gitignore`.
- Token login disimpan CLI di luar repository. Pastikan dengan `git status` (langkah 2).

### Langkah (hanya setelah izin 03C-2)

**0. Persiapan**
```sh
cd /home/ilhamfirmansyah/perkuliahan/Inkusense_App_clean
whoami                      # harus ilhamfirmansyah
supabase --version          # harus 3.7.0
supabase config validate    # harus valid, tanpa error
git status --short          # catat kondisi awal
```

**1. Login**
```sh
supabase login              # membuka browser
# atau tanpa browser: buka tautan yang dicetak, lalu ikuti petunjuk kode verifikasi
supabase login --no-browser
supabase whoami
supabase projects list      # xiuxpanpxzmzljlggmeh harus ada di daftar
```

**2. Link**
```sh
supabase link --project-ref xiuxpanpxzmzljlggmeh
git status --short          # tidak boleh ada file baru selain yang tercatat di langkah 0
git status --short --ignored supabase/            # .temp/ hanya boleh muncul bertanda !! (diabaikan)
```

**3. Gerbang sebelum push (read-only)**
```sh
supabase migration list --remote=xiuxpanpxzmzljlggmeh
supabase db query --remote=xiuxpanpxzmzljlggmeh --read-only "select current_user, (select count(*) from pg_tables where schemaname = 'public') as tabel_public"
```
- Hasil yang diharapkan: kolom remote untuk 10 migration masih kosong, dan `tabel_public` = 0 (sama dengan inspeksi 03B: `public` kosong).
- Bila berbeda, **berhenti** dan laporkan.

**4. Dry run**
```sh
supabase db push --remote=xiuxpanpxzmzljlggmeh --skip-vault --dry-run
```
- Harus menampilkan tepat 10 file, berurutan `20261219000100_private_schema.sql` … `20261219001000_integrity_fixes.sql`.

**5. Push migration**
```sh
supabase db push --remote=xiuxpanpxzmzljlggmeh --skip-vault
supabase migration list --remote=xiuxpanpxzmzljlggmeh   # local = remote untuk 10 versi
```
- Bila gagal di tengah, **jangan langsung diulang**. Jalankan `migration list` dulu untuk melihat migration mana yang sudah tercatat.

**6. Seed**

Seed bisa dijalankan di sesi 03C-2 yang sama, atau ditunda ke 03C-3 sesuai keputusan pemilik project.
```sh
supabase db push --remote=xiuxpanpxzmzljlggmeh --skip-vault --include-seed --dry-run
supabase db push --remote=xiuxpanpxzmzljlggmeh --skip-vault --include-seed
```
- `--help` tidak menjelaskan apakah seed tetap dijalankan bila semua migration sudah diterapkan. Karena itu baca keluaran dry-run dulu: `seed.sql` harus disebut.
- Bila `seed.sql` tidak disebut, gunakan cadangan: tempel isi `supabase/seed.sql` di SQL Editor dashboard (berjalan sebagai `postgres`). Seed idempoten, jadi aman diulang.

**7. Verifikasi**
```sh
supabase migration list --remote=xiuxpanpxzmzljlggmeh
supabase db advisors --remote=xiuxpanpxzmzljlggmeh --type security --level info
supabase db query --remote=xiuxpanpxzmzljlggmeh --read-only "select count(*) as akun_uji_tersisa from auth.users where email like '%@rls-test.invalid'"
```

*Advisor*
- Temuan yang diharapkan hanya lint 0028/0029 untuk `create_child_profile` (disengaja) dan `rls_auto_enable` (bawaan Supabase). Lihat `docs/KNOWN_ISSUES.md` M-19.

*Pemeriksaan SQL*
- Jalankan `verification/post_migration_checks.sql` (C00–C08) dan `verification/seed_checks.sql` (S01–S04) **per query**:
  - di SQL Editor; atau
  - dengan `supabase db query --remote=xiuxpanpxzmzljlggmeh --read-only "<satu query>"`.
- Perilaku `db query -f` untuk file berisi banyak query belum diverifikasi.
- Hasil yang diharapkan:
  - C00 = 0 baris dan C08 = 0;
  - C01–C07 dan S01–S04 sama dengan hasil Mumbai (`docs/DATABASE_RLS_MATRIX.md` bagian 6, `docs/DATABASE_SEED_PLAN.md` bagian 6.1).

*Uji RLS*
- `verification/rls_scenarios.sql` hanya untuk database tanpa data asli. Jalankan **hanya bila** Singapore masih tanpa pengguna aplikasi, dan hanya dengan izin.
- File ini satu blok `DO`. Semua perubahannya selalu dibatalkan karena blok diakhiri RAISE EXCEPTION.
- Harus dijalankan sebagai `postgres` (lihat `current_user` di langkah 3). Bila `current_user` bukan `postgres`, jalankan di SQL Editor.
  ```sh
  supabase db query --remote=xiuxpanpxzmzljlggmeh -f supabase/verification/rls_scenarios.sql
  ```
- Tanpa `--read-only`, CLI meminta konfirmasi untuk target hosted. Itu wajar: uji ini menulis lalu membatalkan semuanya.
- Perintah keluar dengan error **yang disengaja**. Pesannya harus diawali `HASIL UJI RLS` dan menyebut `176 dari 176 lulus, 2 belum diuji`.
- Setelah itu jalankan C08 sekali lagi; hasilnya harus 0.

**8. Selesai**
```sh
git status --short          # sama dengan langkah 0; tidak ada .temp, token, atau .env baru
supabase logout             # opsional: menghapus access token lokal
```
- `supabase unlink` (hanya lokal) menghapus tautan project bila tidak dibutuhkan lagi.
