# supabase/ — skema database InkuSense v1

Dibuat di Tahap 03C-1 (2026-12-19). Desain: `docs/DATABASE_DESIGN.md`, `docs/DATABASE_RLS_MATRIX.md`, `docs/DATABASE_SEED_PLAN.md`.

**Status (2026-12-19):**
- **Project uji Mumbai `kmjxxwxkfptksjvnqtjm`:** sembilan migration dan seed sudah diterapkan. Uji skenario lulus 165 dari 165; Storage dan Edge Function BELUM DIUJI (`docs/DATABASE_RLS_MATRIX.md` bagian 6).
- **Project Singapore `xiuxpanpxzmzljlggmeh`:** belum diterapkan (03C-2, menunggu persetujuan).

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
| `seed.sql` | konten global: 3 kategori, 3 pembuka, 30 kata, 3 ungkapan, tautan, susunan pembuka. Tanpa gambar. Idempoten |
| `verification/rls_scenarios.sql` | uji skenario RLS 1–20. Satu blok `DO`; akun palsu; **selalu rollback** |
| `verification/post_migration_checks.sql` | pemeriksaan grant, RLS, policy, function (read-only). C00 harus 0 baris |
| `verification/seed_checks.sql` | jumlah kartu dan kalimat hasil pembuka per kartu (read-only) |

## Aturan setiap migration

- Dijalankan sebagai `postgres`.
- Setiap tabel dibuat bersama RLS, policy, constraint, dan index-nya.
- Setiap tabel: `revoke all ... from public, anon, authenticated` (termasuk TRUNCATE, REFERENCES, TRIGGER, MAINTAIN), lalu grant seperlunya, sebagian per kolom.
- Setiap function: `revoke all on function ... from public, anon, authenticated`, lalu `grant execute` hanya ke `authenticated` bila memang dipanggil policy/RPC. Trigger function tidak diberi grant.
- Function SECURITY DEFINER memakai `set search_path = ''` dan nama objek berkualifikasi penuh.
- Role `anon` tidak mendapat hak apa pun. `service_role` tidak diubah.

## Menerapkan dan menguji di database uji (03C-1)

Hanya untuk project uji `kmjxxwxkfptksjvnqtjm` lewat MCP `supabase-inkusense-test`. **Jangan** ke project Singapore `xiuxpanpxzmzljlggmeh`.

1. **Gerbang:** pastikan `project_ref` cocok, schema `public` tidak punya tabel, dan belum ada migration. Bila tidak cocok, berhenti.
2. **Uji kering:**
   - Jalankan sembilan migration, `seed.sql` (dua kali), `verification/rls_scenarios.sql`, `verification/post_migration_checks.sql`, dan `verification/seed_checks.sql` dalam **satu transaksi yang diakhiri ROLLBACK**.
   - Di dalamnya tidak boleh ada BEGIN, COMMIT, atau ROLLBACK lain. Blok `begin … end` milik PL/pgSQL bukan kontrol transaksi.
   - Setelah rollback, pastikan database kembali kosong.
3. Bila uji kering lulus, terapkan sembilan migration berurutan (`apply_migration`, satu per file, **tidak paralel**), lalu jalankan `seed.sql`.
4. Jalankan `seed.sql` sekali lagi. Isi keempat tabel konten harus sama persis (bandingkan md5), tanpa data ganda.
5. Jalankan `verification/rls_scenarios.sql` sebagai satu perintah. Hasilnya ada di pesan error yang diawali `HASIL UJI RLS`. Error itu disengaja agar semua data uji dibatalkan. Hasil yang diharapkan: `165 dari 165 lulus, 2 belum diuji`.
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

**Project Singapore nanti hanya diterapkan lewat Supabase CLI (`supabase db push`)**, bukan lewat MCP, supaya versi migration di database sama dengan nama file di folder ini. Langkahnya dirinci di 03C-2, setelah disetujui. Kredensial database dimasukkan sendiri oleh pemilik project di terminalnya dan tidak ditulis di repository.

Bila Supabase CLI kelak dipakai di project Mumbai, riwayat migration-nya harus diselaraskan lebih dulu, atau project uji dibuat ulang dari kosong.
