-- InkuSense v1 · 02 · identitas akun: profiles, app_operators, trigger akun baru
--
-- DATABASE_DESIGN.md 6.1 dan 8; V-10, V-12, V-16.

-- ---------------------------------------------------------------------------
-- profiles (1:1 dengan auth.users). Tanpa email: sumbernya auth.users.
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text check (full_name is null or char_length(full_name) <= 120),
  phone text check (phone is null or char_length(phone) <= 30),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.profiles is 'Data akun pendamping. Dibuat trigger saat daftar; tamu tidak punya baris.';

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

alter table public.profiles enable row level security;

revoke all on table public.profiles from public, anon, authenticated;
grant select on table public.profiles to authenticated;
grant update (full_name, phone) on table public.profiles to authenticated;

create policy profiles_no_guest on public.profiles
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy profiles_select_own on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- app_operators: diisi hanya lewat SQL Editor/dashboard (keputusan 6, V-16).
-- Klien hanya dapat melihat barisnya sendiri; tidak ada hak tulis.
-- ---------------------------------------------------------------------------
create table public.app_operators (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

comment on table public.app_operators is 'Akun yang boleh mengubah konten global. Diisi administratif, bukan dari aplikasi.';

alter table public.app_operators enable row level security;

revoke all on table public.app_operators from public, anon, authenticated;
grant select on table public.app_operators to authenticated;

create policy app_operators_select_own on public.app_operators
  for select to authenticated
  using (user_id = (select auth.uid()));

-- Pemanggil adalah operator terdaftar (bukan tamu).
create function private.is_operator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_registered()
     and exists (
       select 1 from public.app_operators o
       where o.user_id = (select auth.uid())
     );
$$;

revoke all on function private.is_operator() from public, anon, authenticated;
grant execute on function private.is_operator() to authenticated;

-- ---------------------------------------------------------------------------
-- Profil otomatis untuk akun baru. Tamu dilewati (V-10); nama dari metadata
-- full_name atau name (V-12). Dibuat sesederhana mungkin: error di sini
-- menggagalkan pendaftaran.
-- ---------------------------------------------------------------------------
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(new.is_anonymous, false) then
    return new;
  end if;

  insert into public.profiles (id, full_name)
  values (
    new.id,
    pg_catalog.left(
      nullif(
        pg_catalog.btrim(coalesce(new.raw_user_meta_data ->> 'full_name',
                                  new.raw_user_meta_data ->> 'name')),
        ''),
      120)
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

revoke all on function private.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- Tamu yang meningkatkan akunnya menjadi akun email/Google.
create trigger on_auth_user_upgraded
  after update of is_anonymous on auth.users
  for each row
  when (old.is_anonymous is true and new.is_anonymous is false)
  execute function private.handle_new_user();
