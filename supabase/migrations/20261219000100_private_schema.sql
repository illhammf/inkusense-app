-- InkuSense v1 · 01 · schema private dan fungsi pembantu umum
--
-- Dijalankan sebagai role postgres.
-- Schema private TIDAK boleh ditambahkan ke "Exposed schemas" Data API (V-19).
-- Setiap function baru: hak EXECUTE dicabut dari PUBLIC dan anon, lalu diberi seperlunya.
-- Function SECURITY DEFINER memakai search_path kosong dan nama objek berkualifikasi penuh.

create schema if not exists private;

revoke all on schema private from public, anon, authenticated;
-- authenticated butuh USAGE agar policy RLS dapat memanggil fungsi pembantu di sini.
grant usage on schema private to authenticated;

-- Mengisi updated_at pada setiap UPDATE.
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := pg_catalog.now();
  return new;
end;
$$;

revoke all on function private.set_updated_at() from public, anon, authenticated;

-- Pemanggil sudah login dan bukan tamu (klaim JWT is_anonymous).
-- Bukan SECURITY DEFINER: hanya membaca klaim JWT pemanggil.
create function private.is_registered()
returns boolean
language sql
stable
set search_path = ''
as $$
  select (select auth.uid()) is not null
     and coalesce(((select auth.jwt()) ->> 'is_anonymous')::boolean, false) = false;
$$;

revoke all on function private.is_registered() from public, anon, authenticated;
grant execute on function private.is_registered() to authenticated;
