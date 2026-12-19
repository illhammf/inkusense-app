# InkuSense — Matriks RLS (usulan)

Terakhir diperbarui: 2026-12-19 (Tahap 03C-1b). Policy ada di migration `supabase/migrations/`, dan skenario bagian 5 ada sebagai uji di `supabase/verification/rls_scenarios.sql`. **Keduanya sudah dijalankan di project uji Mumbai `kmjxxwxkfptksjvnqtjm`: 176 dari 176 pemeriksaan lulus** (setelah perbaikan 03C-1b). Storage (skenario 12) dan Edge Function (bagian skenario 14) BELUM DIUJI (bagian 6). Di project Singapore uji yang sama juga lulus 176 dari 176 setelah 03C-2 (2026-12-19, dilaporkan pemilik project, tidak diverifikasi langsung oleh AI). Contoh SQL di bagian 3–4 adalah versi 03A; yang berlaku adalah migration. Koreksi dari validasi 03B (`DATABASE_DESIGN.md` bagian 13) sudah dimasukkan: satu owner per anak (V-01, V-04), konten hanya untuk `authenticated` (V-14, diputuskan), dan pola policy berbasis daftar anak (V-20).

## 1. Prinsip

1. RLS aktif di **semua** tabel `public`; tanpa policy = ditolak.
2. Role `anon` (tanpa login): **tidak mendapat grant apa pun**.
3. Tamu Supabase memakai role `authenticated` dengan klaim `is_anonymous`. Policy `restrictive` menolak tamu pada semua data privat.
4. Kepemilikan ditentukan dari `auth.uid()` dan `child_caregivers`, bukan dari nilai kiriman klien. `with check` mencegah pemalsuan `user_id`, `recorded_by`, dan `child_id`.
5. Hak operator dari tabel `app_operators`, **bukan** dari `user_metadata` (bisa diubah pengguna sendiri).
6. Tidak ada policy `using (true)` pada data privat.
7. Pemeriksaan di UI hanya untuk kenyamanan.

## 2. Matriks

Singkatan: **O** owner, **E** editor, **V** viewer anak terkait; **Self** baris sendiri; **Op** operator; **User** login non-tamu; **—** tidak diizinkan.

| Tabel | SELECT | INSERT | UPDATE | DELETE | Tamu |
|---|---|---|---|---|---|
| profiles | Self | — (trigger) | Self (full_name, phone) | — (cascade) | — |
| kontak_pendamping | Self | Self | Self (nama, nomor_telepon, hubungan) | Self | — |
| child_profiles | O, E, V | — (RPC `create_child_profile`) | O, E | O | — |
| child_caregivers | Self; O untuk anaknya | — (RPC) | — (alih kepemilikan lewat RPC, v2) | O untuk baris non-owner; Self keluar bila bukan owner | — |
| app_operators | Self | — | — | — | — |
| communication_events | O, E, V | O, E; `recorded_by = auth.uid()` | — | O, E | — |
| quiz_attempts | O, E, V | O, E; sda | — | O, E | — |
| card_categories | semua `authenticated` bila aktif; Op semua | Op | Op | Op | baca (aktif) |
| communication_cards (global) | semua `authenticated` bila aktif; Op semua | Op | Op | Op | baca |
| communication_cards (pribadi anak) | O, E, V | O, E; bukan `starter`; `created_by = auth.uid()` | O, E (kolom: label, spoken_text, starter_override, color_role, image_path, icon_name, sort_order, is_active) | O, E | — |
| card_category_links | ikut kartu (global: semua `authenticated`; pribadi: O, E, V) | global: Op; pribadi: O, E anak pemilik kartu | — (hapus lalu tambah) | sama dengan INSERT | baca (global) |
| starter_sequences | semua `authenticated` | Op | Op | Op | baca |
| ingatku_data, tutorial_isyaratku_data, isyaratku_kamus | semua `authenticated` | Op | Op | Op | baca |
| schedules | O, E, V | O, E; `created_by = auth.uid()` | O, E (bukan child_id) | O, E | — |
| schedule_completions | O, E, V (lewat jadwal) | O, E; `recorded_by` diisi trigger | O, E (kolom status) | O, E | — |
| child_card_settings (v2) | O, E, V | O, E | O, E | O, E | — |
| communication_event_cards (v2) | ikut event | ikut event (O, E) | — | cascade | — |
| caregiver_invitations (v2) | O | O (via RPC) | — | O | — |

`—` pada INSERT berarti tidak ada policy dan tidak ada grant untuk klien.

**Konten hanya untuk `authenticated` (V-14, diputuskan 2026-12-19):** kolom "Tamu" berarti tamu anonim yang sudah sign-in. Role `anon` (belum sign-in sama sekali) tidak mendapat hak, sehingga sinkronisasi konten saat aplikasi dibuka sebelum login akan ditolak dan memakai cache.

**Tautan kartu–kategori:** policy membaca `owner_child_id` kartu yang ditautkan, sehingga pendamping anak A tidak bisa memasukkan kartu pribadi anak B ke kategori mana pun. `starter_sequences` hanya boleh merujuk kartu global `starter` (trigger).

**Hak bawaan database (hasil Q11):** tabel baru di `public` otomatis memberi TRUNCATE/REFERENCES/TRIGGER/MAINTAIN kepada `anon` dan `authenticated`, dan function baru bisa dijalankan PUBLIC. Setiap migration wajib `revoke all on <tabel> from anon, authenticated` dan `revoke execute on function <f> from public, anon` sebelum memberi grant yang dibutuhkan.

**Aturan owner (V-01, V-04):** maksimal satu `owner` per anak (unique index parsial). Owner tidak dapat dihapus dari `child_caregivers` oleh klien; anak dihapus atau kepemilikan dialihkan lewat RPC.

RLS tidak membatasi kolom, jadi pembatasan "kolom tertentu" memakai grant per kolom, contoh `grant update (full_name, phone) on public.profiles to authenticated`.

## 3. Fungsi pembantu

Policy pada `child_caregivers` yang membaca tabelnya sendiri akan rekursif, jadi pemeriksaan dipindah ke fungsi SECURITY DEFINER di schema `private`.

| Fungsi | Mengembalikan |
|---|---|
| `private.is_registered()` | login dan bukan tamu (bukan SECURITY DEFINER) |
| `private.is_operator()` | pemanggil terdaftar dan ada di `app_operators` |
| `private.my_child_ids()` | anak yang didampingi pemanggil (semua role) |
| `private.my_editable_child_ids()` | anak dengan role pemanggil `owner`/`editor` |
| `private.my_owned_child_ids()` | anak dengan role pemanggil `owner` |
| `private.child_role(child_id)` | role pemanggil untuk anak itu, atau null (disiapkan untuk Storage) |

Di migration, semua policy data anak memakai pola `child_id in (select private.my_..._child_ids())` (V-20).

```sql
create schema if not exists private;

create function private.child_role(p_child uuid)
returns text
language sql stable security definer set search_path = ''
as $$
  select role from public.child_caregivers
  where child_id = p_child and user_id = (select auth.uid())
$$;

create function private.is_registered()
returns boolean
language sql stable set search_path = ''
as $$
  select (select auth.uid()) is not null
     and coalesce((select auth.jwt() ->> 'is_anonymous')::boolean, false) = false
$$;

revoke execute on all functions in schema private from public, anon;
grant usage on schema private to authenticated;
grant execute on all functions in schema private to authenticated;
```

Untuk tabel bervolume besar (riwayat), policy sebaiknya memakai `child_id in (select private.my_child_ids())` agar daftar anak dihitung sekali per query, bukan sekali per baris (V-20). Contoh di bagian 4 masih memakai `child_role` untuk kejelasan.

Risiko: fungsi ini melewati RLS. Karena itu hanya menjawab tentang **pemanggil sendiri** (tanpa parameter user), `search_path` dikosongkan, dan tidak diekspos lewat Data API. `private.is_operator()` dibuat dengan pola yang sama.

## 4. Contoh policy

```sql
alter table public.communication_events enable row level security;
revoke all on public.communication_events from anon, authenticated;
grant select, insert, delete on public.communication_events to authenticated;

create policy events_no_guest on public.communication_events
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy events_select on public.communication_events
  for select to authenticated
  using (private.child_role(child_id) is not null);

create policy events_insert on public.communication_events
  for insert to authenticated
  with check (
    private.child_role(child_id) in ('owner', 'editor')
    and recorded_by = (select auth.uid())
  );

create policy events_delete on public.communication_events
  for delete to authenticated
  using (private.child_role(child_id) in ('owner', 'editor'));
```

Kartu: global dan pribadi dalam satu tabel, sehingga `using` **dan** `with check` harus keduanya diisi.

```sql
create policy cards_select on public.communication_cards
  for select to authenticated
  using (
    (owner_child_id is null and (is_active or (select private.is_operator())))
    or (owner_child_id is not null and private.child_role(owner_child_id) is not null)
  );

create policy cards_update on public.communication_cards
  for update to authenticated
  using (
    case when owner_child_id is null then (select private.is_operator())
         else private.child_role(owner_child_id) in ('owner', 'editor') end
  )
  with check (
    case when owner_child_id is null then (select private.is_operator())
         else private.child_role(owner_child_id) in ('owner', 'editor') end
  );
```

Karena tamu memakai role `authenticated`, policy tulis kartu juga harus mensyaratkan `private.is_registered()`.

### Storage

| Bucket | SELECT | INSERT / UPDATE / DELETE |
|---|---|---|
| `content` | publik (URL) | Op |
| `child-media` | pendamping anak pada folder pertama path | O, E anak tersebut |

```sql
create policy child_media_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'child-media'
    and private.child_role(((storage.foldername(name))[1])::uuid) is not null
  );
```

## 5. Skenario uji wajib (sebelum dianggap aman)

Akun: **A** (owner anak X), **B** (tanpa relasi), **C** (viewer anak X), **D** (editor anak X), **G** tamu, **N** tanpa login.

| # | Aksi | Harus |
|---|---|---|
| 1 | B membaca/mengubah/menghapus event, anak, kartu pribadi X | 0 baris / ditolak |
| 2 | B insert event dengan `child_id` = X | ditolak |
| 3 | A insert event dengan `recorded_by` = B | ditolak |
| 4 | B insert `child_caregivers` untuk X | ditolak |
| 5 | C membaca / menulis data X | boleh / ditolak |
| 6 | D mengubah role atau menghapus anak X | ditolak |
| 7 | A menghapus atau menurunkan dirinya sebagai owner; A menambah owner kedua | ditolak |
| 8 | A mengubah kartu pribadi menjadi global (`owner_child_id = null`) | ditolak |
| 9 | A (bukan operator) menulis konten global | ditolak |
| 10 | G membaca konten / menulis event, kontak | boleh / ditolak |
| 11 | N membaca tabel apa pun | ditolak |
| 12 | B membaca file `child-media` milik X | ditolak |
| 13 | A membaca `kontak_pendamping` atau `profiles` milik B | 0 baris |
| 14 | A hapus akun saat anak X masih punya D (lewat Edge Function **dan** lewat dashboard) | ditolak dengan pesan jelas sampai kepemilikan dialihkan |
| 15 | Tamu G meningkatkan akun menjadi akun email | baris `profiles` terbentuk; akses data privat mengikuti akun baru |
| 16 | A menautkan kartu pribadi anak lain (milik B) ke kategori | ditolak |
| 17 | C (viewer) membuat/mengubah jadwal atau menandai selesai untuk X | ditolak |
| 18 | B membaca jadwal atau status jadwal anak X | 0 baris |
| 19 | A membuat anak ke-11 | ditolak |
| 20 | `anon` / `authenticated` menjalankan TRUNCATE pada tabel aplikasi | ditolak |

## 6. Status uji (Tahap 03C-1 dan 03C-1b)

Uji ada di `supabase/verification/rls_scenarios.sql`: satu transaksi dengan akun palsu `*@rls-test.invalid`, yang selalu dibatalkan di akhir. Setiap skenario punya pemeriksaan negatif dan kontrol positif (ID `..-kontrol`), agar hasil "0 baris" tidak lulus hanya karena datanya memang tidak ada.

**2026-12-19: dijalankan di project uji Mumbai `kmjxxwxkfptksjvnqtjm`**, lewat MCP `supabase-inkusense-test` saja:

1. **03C-1, uji kering:** 9 migration, seed (dua kali), skenario ini, `post_migration_checks.sql`, dan `seed_checks.sql` dijalankan dalam satu transaksi yang diakhiri ROLLBACK. Hasilnya **165 dari 165 lulus**, 2 BELUM DIUJI. Setelah rollback database kembali kosong.
2. **03C-1, setelah migration diterapkan:** uji dijalankan ulang dan hasilnya sama, 165 dari 165. Akun uji yang tertinggal: 0.
3. **03C-1b:** 11 pemeriksaan baru (bagian 6.3), lalu migration ke-10. Uji kering 176/176, dan setelah diterapkan juga 176/176. Akun uji yang tertinggal: 0.

| # | ID pemeriksaan | Jumlah | Status |
|---|---|---|---|
| 1 | 01a–01j, 01-kontrol-a/b, 01-utuh | 13 | LULUS |
| 2 | 02 | 1 | LULUS |
| 3 | 03, 03b, 03-kontrol | 3 | LULUS |
| 4 | 04a, 04b | 2 | LULUS |
| 5 | 05a–05j | 10 | LULUS |
| 6 | 06a–06e, 06-kontrol-a/b/c, 06-utuh | 9 | LULUS |
| 7 | 07a–07f (termasuk lapis trigger dan unique index), 07-kontrol-a–d | 10 | LULUS |
| 8 | 08a–08d, 08-kontrol | 5 | LULUS |
| 9 | 09a–09n, 09-kontrol-a–i | 23 | LULUS |
| 10 | 10a–10j | 10 | LULUS |
| 11 | 11a (16 tabel), 11b–11d | 4 | LULUS |
| 12 | 12 | 1 | **BELUM DIUJI**: bucket `child-media` belum ada (v2) |
| 13 | 13a–13h, 13-kontrol-a/b, 13-utuh | 11 | LULUS |
| 14 | 14a–14d dengan 14a-utuh, 14b-bersih, 14c-utuh, 14d-bersih, 14d-yatim | 9 | LULUS (database). Bagian Edge Function (14-edge): **BELUM DIUJI** (03C-5) |
| 15 | 15a–15e (trigger upgrade tamu) | 5 | LULUS |
| 16 | 16a–16d, 16-kontrol-a/b | 6 | LULUS |
| 17 | 17a–17f, 17-kontrol-a/b/c | 9 | LULUS |
| 18 | 18a–18e | 5 | LULUS |
| 19 | 19, 19-kontrol | 2 | LULUS |
| 20 | 20a (authenticated), 20b (anon), 16 tabel | 2 | LULUS |
| — | P-01–P-16 (trigger profil, RPC) | 16 | LULUS |
| — | T-01–T-10 (constraint dan trigger) | 10 | LULUS |
| — | T-11, T-11-kontrol, T-11-ubah (stempel status jadwal, 03C-1b) | 3 | LULUS |
| — | T-12a/b, T-12-kontrol-a/b/c, T-12-ulang (`created_at` riwayat, 03C-1b) | 6 | LULUS |
| — | T-13, T-13-kontrol (`total_questions > 0`, 03C-1b) | 2 | LULUS |
| | **Total** | **176 + 2** | **176 lulus, 2 belum diuji** |

Uji dijalankan sebagai `postgres`; peran pengguna disimulasikan dengan `set local role` dan klaim JWT. Skenario 12 dan 14-edge tidak ditulis lulus.

### 6.1 Uji yang diperketat (03C-1 lanjutan)

Dua uji ternyata bisa lulus walaupun policy salah. Yang diubah ujinya, bukan policy:

| ID | Masalah | Perbaikan |
|---|---|---|
| 10e | Memeriksa `count(*) >= 0`, yang selalu benar. Policy `using (false)` pada `starter_sequences`, `ingatku_data`, `tutorial_isyaratku_data`, atau `isyaratku_kamus` tetap lulus | Kontrol baru 09-kontrol-h dan 09-kontrol-i: operator membuat data IngatKu dan tutorial. 10e kini harus melihat tepat 1 baris dari tiap tabel (`ok:1/1/1/1`) |
| 14d-bersih | Judulnya "kesepuluh anak terhapus", tetapi yang dihitung hanya anak X. Bila penghapusan akun meninggalkan anak 2–10 tanpa owner, uji tetap lulus | Kini menghitung kesepuluh anak A. Uji baru **14d-yatim**: tidak boleh ada `child_profiles` tanpa owner |

**Bukti uji baru bisa gagal.** Dalam transaksi terpisah yang dibatalkan, dua kesalahan sengaja dipasang:
- `starter_sequences_select` diganti `using (false)`;
- `purge_owned_children` hanya menghapus anak yang punya riwayat, dan `protect_child_owner` dibuat melewatkan DELETE.

Hasilnya 162 dari 165 lulus, dan tepat tiga uji gagal: 10e (`ok:1/1/1/0`), 14d-bersih (`ok:9/1`), dan 14d-yatim (`ok:9`). Uji versi lama akan tetap lulus pada kesalahan yang sama.

### 6.2 Pemeriksaan grant dan RLS (`post_migration_checks.sql`)

Hasil sama di uji kering dan di database yang sudah diterapkan. Tabel ini sudah mencakup migration ke-10 (03C-1b).

| ID | Hasil |
|---|---|
| C00 | 0 pelanggaran. Sejak 03C-1b C00 juga memeriksa kolom stempel server (`created_at` riwayat dan kuis, `recorded_at`/`recorded_by` status jadwal) yang dapat diisi klien |
| C01 | 16 tabel; semua RLS aktif; pemilik `postgres`; total 61 policy |
| C02 | Hak tabel hanya untuk `authenticated`. Tidak ada hak untuk `anon` atau PUBLIC, dan tidak ada TRUNCATE, REFERENCES, atau TRIGGER |
| C03 | Hak per kolom sesuai desain: UPDATE di `child_profiles`, `communication_cards`, `kontak_pendamping`, `profiles`, `schedules`, `schedule_completions` (hanya `status`); INSERT `schedule_completions` (`schedule_id`, `occurrence_date`, `status`); sejak 03C-1b INSERT `communication_events` (`id`, `child_id`, `recorded_by`, `kind`, `text_content`, `sign_mode`, `occurred_at`) dan `quiz_attempts` (`id`, `child_id`, `recorded_by`, `score`, `total_questions`, `occurred_at`) |
| C04 | 15 function aplikasi, semua `search_path=""`; tidak ada yang bisa dijalankan `anon` atau PUBLIC. Yang bisa dijalankan `authenticated` hanya helper policy dan RPC `create_child_profile`. Baris ke-16 adalah `public.rls_auto_enable` bawaan Supabase (lihat `KNOWN_ISSUES.md` H-01) |
| C05 | 61 policy |
| C06 | 17 trigger, 3 di antaranya di `auth.users` |
| C07 | Schema `private`: `anon` tanpa USAGE; `authenticated` USAGE tanpa CREATE. Schema `public`: USAGE untuk `anon` dan `authenticated` (bawaan Supabase; `anon` tidak punya hak tabel apa pun, lihat C02), `authenticated` tanpa CREATE |
| C08 | Akun uji tersisa: 0 |

Pemeriksaan pengganti Security Advisor ada di `KNOWN_ISSUES.md` (H-01), karena `get_advisors` tidak tersedia di MCP uji.

### 6.3 Perbaikan setelah review independen (03C-1b)

Review independen mereproduksi 165/165, tetapi menemukan tiga celah yang tidak tertangkap uji. Perbaikannya ada di migration `20261219001000_integrity_fixes.sql` (`DATABASE_DESIGN.md` 13.8).

| Uji | Yang dibuktikan |
|---|---|
| T-11-kontrol | Persiapan: dua status jadwal X yang dicatat D diberi `recorded_at` lama (2026-01-02). Trigger stempel dimatikan sebentar agar persiapan ini tidak ikut memicunya |
| T-11 | Setelah akun D dihapus, kedua status itu: `recorded_by` null, `recorded_at` tetap waktu lama (`2/2/2`) |
| T-11-ubah | Status yang diubah A tetap diberi `recorded_by` = A dan `recorded_at` baru (trigger masih berjalan saat `status` berubah) |
| T-12a, T-12b | Klien mengirim `created_at` pada riwayat komunikasi atau skor kuis: ditolak (42501) |
| T-12-kontrol-a/b | `id`, `child_id`, `recorded_by`, dan `occurred_at` tetap boleh dikirim |
| T-12-kontrol-c | `created_at` diisi server, sedangkan `occurred_at` kiriman klien (kemarin) tetap tersimpan |
| T-12-ulang | Event yang sama dikirim ulang dengan `on conflict (id) do nothing` (pola `ignoreDuplicates`): tidak error, tidak dobel (`0/1`) |
| T-13 | `total_questions = 0` ditolak (23514) |
| T-13-kontrol | `total_questions = 1` diterima |

**Bukti uji baru gagal tanpa perbaikan.** Uji baru dijalankan lebih dulu di database uji yang belum diperbaiki:
- hasilnya **172 dari 176 lulus**;
- yang gagal tepat empat uji: T-12a (`ok:1`), T-12b (`ok:1`), T-13 (`ok:1`), dan T-11 (`ok:2/0/2`, artinya `recorded_at` berubah saat akun dihapus);
- C00 juga melaporkan `communication_events.created_at` dan `quiz_attempts.created_at` dapat di-INSERT klien.

Setelah migration ke-10, hasilnya 176/176 dan C00 kosong, baik di uji kering maupun setelah diterapkan.

