-- InkuSense v1 · 03 · profil anak, pendamping, RPC create_child_profile
--
-- DATABASE_DESIGN.md 6.1; V-01, V-04, V-05, V-20, V-23.

-- ---------------------------------------------------------------------------
-- child_profiles: sengaja tanpa usia, diagnosis, atau foto (V-23).
-- ---------------------------------------------------------------------------
create table public.child_profiles (
  id uuid primary key default gen_random_uuid(),
  display_name text not null
    check (btrim(display_name) <> '' and char_length(display_name) <= 60),
  tts_rate numeric(3, 2)
    check (tts_rate is null or tts_rate between 0.10 and 1.00),
  ai_suggestions_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.child_profiles is 'Profil anak. Dibuat lewat RPC create_child_profile; data minimal.';

create trigger child_profiles_set_updated_at
  before update on public.child_profiles
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- child_caregivers: banyak anak <-> banyak pendamping, tepat satu owner (V-01).
-- ---------------------------------------------------------------------------
create table public.child_caregivers (
  child_id uuid not null references public.child_profiles (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('owner', 'editor', 'viewer')),
  created_at timestamptz not null default now(),
  primary key (child_id, user_id)
);

comment on table public.child_caregivers is 'Relasi pendamping-anak. Klien tidak dapat menambah atau mengubah role.';

create unique index child_caregivers_one_owner_idx
  on public.child_caregivers (child_id)
  where role = 'owner';

create index child_caregivers_user_id_idx
  on public.child_caregivers (user_id);

-- ---------------------------------------------------------------------------
-- Fungsi pembantu RLS. SECURITY DEFINER agar policy tidak rekursif membaca
-- child_caregivers. Hanya menjawab tentang pemanggil sendiri (tanpa parameter
-- user) dan tidak diekspos Data API.
-- ---------------------------------------------------------------------------
create function private.my_child_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select cc.child_id
  from public.child_caregivers cc
  where cc.user_id = (select auth.uid());
$$;

create function private.my_editable_child_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select cc.child_id
  from public.child_caregivers cc
  where cc.user_id = (select auth.uid())
    and cc.role in ('owner', 'editor');
$$;

create function private.my_owned_child_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select cc.child_id
  from public.child_caregivers cc
  where cc.user_id = (select auth.uid())
    and cc.role = 'owner';
$$;

-- Role pemanggil untuk satu anak, atau null. Disiapkan untuk policy Storage.
create function private.child_role(p_child_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select cc.role
  from public.child_caregivers cc
  where cc.child_id = p_child_id
    and cc.user_id = (select auth.uid());
$$;

revoke all on function private.my_child_ids() from public, anon, authenticated;
revoke all on function private.my_editable_child_ids() from public, anon, authenticated;
revoke all on function private.my_owned_child_ids() from public, anon, authenticated;
revoke all on function private.child_role(uuid) from public, anon, authenticated;
grant execute on function private.my_child_ids() to authenticated;
grant execute on function private.my_editable_child_ids() to authenticated;
grant execute on function private.my_owned_child_ids() to authenticated;
grant execute on function private.child_role(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Owner tidak dapat dihapus atau diturunkan selama anaknya masih ada (V-04).
-- Saat anak dihapus, cascade ke baris ini diizinkan karena anaknya sudah tidak ada.
-- Lapis kedua di bawah grant/policy; juga berlaku untuk SQL Editor.
-- ---------------------------------------------------------------------------
create function private.protect_child_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_lost boolean := false;
begin
  if old.role = 'owner' then
    if tg_op = 'DELETE' then
      v_owner_lost := true;
    else
      v_owner_lost := new.role <> 'owner'
                      or new.child_id <> old.child_id
                      or new.user_id <> old.user_id;
    end if;
  end if;

  if v_owner_lost
     and exists (select 1 from public.child_profiles c where c.id = old.child_id)
  then
    raise exception 'Owner profil anak tidak dapat dihapus atau diturunkan selama profil anak masih ada'
      using errcode = '55000',
            hint = 'Hapus profil anak atau alihkan kepemilikan lebih dulu.';
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke all on function private.protect_child_owner() from public, anon, authenticated;

create trigger child_caregivers_protect_owner
  before update or delete on public.child_caregivers
  for each row execute function private.protect_child_owner();

-- ---------------------------------------------------------------------------
-- RPC: membuat anak + relasi owner dalam satu transaksi. Menolak tamu.
-- Maksimal 10 anak milik (owner) per akun (V-05).
-- ---------------------------------------------------------------------------
create function public.create_child_profile(
  p_display_name text,
  p_tts_rate numeric default null,
  p_ai_suggestions_enabled boolean default false
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_child_id uuid;
begin
  if v_uid is null or not private.is_registered() then
    raise exception 'Profil anak hanya dapat dibuat oleh akun terdaftar'
      using errcode = '42501';
  end if;

  -- Serialisasi per akun agar pemeriksaan batas tidak bisa dilewati oleh dua
  -- permintaan bersamaan.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('inkusense.create_child_profile'),
    pg_catalog.hashtext(v_uid::text));

  if (select count(*)
      from public.child_caregivers cc
      where cc.user_id = v_uid and cc.role = 'owner') >= 10 then
    raise exception 'Batas 10 profil anak per akun sudah tercapai'
      using errcode = 'P0001';
  end if;

  insert into public.child_profiles (display_name, tts_rate, ai_suggestions_enabled)
  values (pg_catalog.btrim(p_display_name), p_tts_rate,
          coalesce(p_ai_suggestions_enabled, false))
  returning id into v_child_id;

  insert into public.child_caregivers (child_id, user_id, role)
  values (v_child_id, v_uid, 'owner');

  return v_child_id;
end;
$$;

revoke all on function public.create_child_profile(text, numeric, boolean) from public, anon, authenticated;
grant execute on function public.create_child_profile(text, numeric, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- RLS child_profiles
-- ---------------------------------------------------------------------------
alter table public.child_profiles enable row level security;

revoke all on table public.child_profiles from public, anon, authenticated;
grant select, delete on table public.child_profiles to authenticated;
grant update (display_name, tts_rate, ai_suggestions_enabled)
  on table public.child_profiles to authenticated;

create policy child_profiles_no_guest on public.child_profiles
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy child_profiles_select on public.child_profiles
  for select to authenticated
  using (id in (select private.my_child_ids()));

create policy child_profiles_update on public.child_profiles
  for update to authenticated
  using (id in (select private.my_editable_child_ids()))
  with check (id in (select private.my_editable_child_ids()));

create policy child_profiles_delete on public.child_profiles
  for delete to authenticated
  using (id in (select private.my_owned_child_ids()));

-- ---------------------------------------------------------------------------
-- RLS child_caregivers: baca baris sendiri dan semua baris anak miliknya.
-- Hapus hanya baris non-owner: owner mengeluarkan pendamping, atau pendamping
-- keluar sendiri. Tidak ada INSERT/UPDATE dari klien (v2: RPC undangan dan
-- pengalihan kepemilikan).
-- ---------------------------------------------------------------------------
alter table public.child_caregivers enable row level security;

revoke all on table public.child_caregivers from public, anon, authenticated;
grant select, delete on table public.child_caregivers to authenticated;

create policy child_caregivers_no_guest on public.child_caregivers
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy child_caregivers_select on public.child_caregivers
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or child_id in (select private.my_owned_child_ids())
  );

create policy child_caregivers_delete on public.child_caregivers
  for delete to authenticated
  using (
    role <> 'owner'
    and (
      user_id = (select auth.uid())
      or child_id in (select private.my_owned_child_ids())
    )
  );
