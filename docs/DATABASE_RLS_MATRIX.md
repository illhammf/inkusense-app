# InkuSense — Matriks RLS (usulan)

Terakhir diperbarui: 2026-12-19 (Tahap 03B lanjutan). **Contoh SQL di sini belum pernah dijalankan atau diuji.** Keamanan harus dibuktikan dengan skenario di bagian 5. Koreksi dari validasi 03B (`DATABASE_DESIGN.md` bagian 13) sudah dimasukkan: satu owner per anak (V-01, V-04), konten hanya untuk `authenticated` (V-14, diputuskan), dan pola policy berbasis daftar anak (V-20).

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
| card_categories | semua `authenticated` | Op | Op | Op | baca |
| communication_cards (global) | semua `authenticated` bila aktif; Op semua | Op | Op | Op | baca |
| communication_cards (pribadi anak) | O, E, V | O, E | O, E (bukan owner_child_id, bukan card_type `starter`) | O, E | — |
| card_category_links | ikut kartu (global: semua `authenticated`; pribadi: O, E, V) | global: Op; pribadi: O, E anak pemilik kartu | — (hapus lalu tambah) | sama dengan INSERT | baca (global) |
| category_starters | semua `authenticated` | Op | Op | Op | baca |
| ingatku_data, tutorial_isyaratku_data, isyaratku_kamus | semua `authenticated` | Op | Op | Op | baca |
| schedules | O, E, V | O, E; `created_by = auth.uid()` | O, E (bukan child_id) | O, E | — |
| schedule_completions | O, E, V (lewat jadwal) | O, E; `recorded_by = auth.uid()` | O, E | O, E | — |
| child_card_settings (v2) | O, E, V | O, E | O, E | O, E | — |
| communication_event_cards (v2) | ikut event | ikut event (O, E) | — | cascade | — |
| caregiver_invitations (v2) | O | O (via RPC) | — | O | — |

`—` pada INSERT berarti tidak ada policy dan tidak ada grant untuk klien.

**Konten hanya untuk `authenticated` (V-14, diputuskan 2026-12-19):** kolom "Tamu" berarti tamu anonim yang sudah sign-in. Role `anon` (belum sign-in sama sekali) tidak mendapat hak, sehingga sinkronisasi konten saat aplikasi dibuka sebelum login akan ditolak dan memakai cache.

**Tautan kartu–kategori:** policy membaca `owner_child_id` kartu yang ditautkan, sehingga pendamping anak A tidak bisa memasukkan kartu pribadi anak B ke kategori mana pun. `category_starters` hanya boleh merujuk kartu global `starter` (trigger).

**Hak bawaan database (hasil Q11):** tabel baru di `public` otomatis memberi TRUNCATE/REFERENCES/TRIGGER/MAINTAIN kepada `anon` dan `authenticated`, dan function baru bisa dijalankan PUBLIC. Setiap migration wajib `revoke all on <tabel> from anon, authenticated` dan `revoke execute on function <f> from public, anon` sebelum memberi grant yang dibutuhkan.

**Aturan owner (V-01, V-04):** maksimal satu `owner` per anak (unique index parsial). Owner tidak dapat dihapus dari `child_caregivers` oleh klien; anak dihapus atau kepemilikan dialihkan lewat RPC.

RLS tidak membatasi kolom, jadi pembatasan "kolom tertentu" memakai grant per kolom, contoh `grant update (full_name, phone) on public.profiles to authenticated`.

## 3. Fungsi pembantu

Policy pada `child_caregivers` yang membaca tabelnya sendiri akan rekursif, jadi pemeriksaan dipindah ke fungsi SECURITY DEFINER di schema `private`.

| Fungsi | Mengembalikan |
|---|---|
| `private.is_operator()` | pemanggil ada di `app_operators` |
| `private.child_role(child_id)` | role pemanggil untuk anak itu, atau null |
| `private.is_registered()` | login dan bukan tamu |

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
