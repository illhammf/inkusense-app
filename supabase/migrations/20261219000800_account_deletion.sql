-- InkuSense v1 · 08 · penghapusan akun (V-06)
--
-- Berlaku sama untuk penghapusan lewat Edge Function (03C-5), dashboard, dan
-- SQL Editor:
-- * Bila akun adalah owner anak yang masih punya pendamping lain: DITOLAK dengan
--   pesan jelas (alihkan kepemilikan atau keluarkan pendamping lain dulu).
-- * Selain itu: semua anak milik akun ini dihapus (beserta riwayat, kartu
--   pribadi, jadwal), lalu cascade menghapus profiles, kontak, dan relasi.
--   recorded_by/created_by di data anak milik bersama menjadi null.

create function private.purge_owned_children()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
    select 1
    from public.child_caregivers mine
    join public.child_caregivers others
      on others.child_id = mine.child_id
     and others.user_id <> mine.user_id
    where mine.user_id = old.id
      and mine.role = 'owner'
  ) then
    raise exception 'Akun tidak dapat dihapus karena masih menjadi owner profil anak yang punya pendamping lain. Alihkan kepemilikan atau keluarkan pendamping lain lebih dulu.'
      using errcode = '55000';
  end if;

  delete from public.child_profiles c
  using public.child_caregivers mine
  where mine.child_id = c.id
    and mine.user_id = old.id
    and mine.role = 'owner';

  return old;
end;
$$;

revoke all on function private.purge_owned_children() from public, anon, authenticated;

create trigger before_auth_user_deleted
  before delete on auth.users
  for each row execute function private.purge_owned_children();
