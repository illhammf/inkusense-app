-- InkuSense v1 · 04 · kontak_pendamping (per akun, keputusan 5)
--
-- Nama kolom mengikuti kode aplikasi (profile_service.dart, kontak_pendamping_screen.dart).

create table public.kontak_pendamping (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  nama text not null
    check (btrim(nama) <> '' and char_length(nama) <= 100),
  nomor_telepon text not null
    check (btrim(nomor_telepon) <> '' and char_length(nomor_telepon) <= 30),
  hubungan text not null
    check (hubungan in ('Orang Tua', 'Wali', 'Guru', 'Saudara', 'Lainnya')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.kontak_pendamping is 'Kontak pendamping milik satu akun.';

create index kontak_pendamping_user_created_idx
  on public.kontak_pendamping (user_id, created_at);

create trigger kontak_pendamping_set_updated_at
  before update on public.kontak_pendamping
  for each row execute function private.set_updated_at();

alter table public.kontak_pendamping enable row level security;

revoke all on table public.kontak_pendamping from public, anon, authenticated;
grant select, insert, delete on table public.kontak_pendamping to authenticated;
grant update (nama, nomor_telepon, hubungan)
  on table public.kontak_pendamping to authenticated;

create policy kontak_pendamping_no_guest on public.kontak_pendamping
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy kontak_pendamping_select_own on public.kontak_pendamping
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy kontak_pendamping_insert_own on public.kontak_pendamping
  for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy kontak_pendamping_update_own on public.kontak_pendamping
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy kontak_pendamping_delete_own on public.kontak_pendamping
  for delete to authenticated
  using (user_id = (select auth.uid()));
