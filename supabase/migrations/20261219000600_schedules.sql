-- InkuSense v1 · 06 · jadwal per anak (keputusan 11)
--
-- DATABASE_DESIGN.md 6.4. Nada dering, path rekaman/musik, URI, dan ID alarm
-- tetap lokal di perangkat. Status per tanggal disimpan di v1 tetapi baru
-- ditampilkan di Riwayat pada v2.

create table public.schedules (
  id uuid primary key default gen_random_uuid(), -- boleh dibuat klien (aman diulang saat sinkronisasi)
  child_id uuid not null references public.child_profiles (id) on delete cascade,
  card_id uuid references public.communication_cards (id) on delete set null,
  title text not null
    check (btrim(title) <> '' and char_length(title) <= 80),
  start_date date not null,
  time_of_day time not null,
  timezone text not null default 'Asia/Jakarta',
  repeat_rule text not null default 'none'
    check (repeat_rule in ('none', 'daily', 'weekly')),
  is_active boolean not null default true,
  created_by uuid default auth.uid() references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.schedules is 'Jadwal anak. weekly = hari yang sama dengan start_date.';

create index schedules_child_start_idx on public.schedules (child_id, start_date);
create index schedules_card_idx on public.schedules (card_id);
create index schedules_created_by_idx on public.schedules (created_by);

create trigger schedules_set_updated_at
  before update on public.schedules
  for each row execute function private.set_updated_at();

-- Zona waktu harus nama IANA yang dikenal; kartu jadwal harus kartu global atau
-- kartu pribadi anak yang sama, dan bukan kartu pembuka. Bukan SECURITY DEFINER:
-- kartu dibaca dengan hak pemanggil.
create function private.check_schedule()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from pg_catalog.pg_timezone_names tz where tz.name = new.timezone
  ) then
    raise exception 'Zona waktu tidak dikenal: %', new.timezone
      using errcode = '22023';
  end if;

  if new.card_id is not null and not exists (
    select 1 from public.communication_cards c
    where c.id = new.card_id
      and c.card_type <> 'starter'
      and (c.owner_child_id is null or c.owner_child_id = new.child_id)
  ) then
    raise exception 'Kartu jadwal harus kartu global atau kartu milik anak yang sama'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

revoke all on function private.check_schedule() from public, anon, authenticated;

create trigger schedules_check
  before insert or update of child_id, card_id, timezone on public.schedules
  for each row execute function private.check_schedule();

alter table public.schedules enable row level security;

revoke all on table public.schedules from public, anon, authenticated;
grant select, insert, delete on table public.schedules to authenticated;
grant update (card_id, title, start_date, time_of_day, timezone, repeat_rule, is_active)
  on table public.schedules to authenticated;

create policy schedules_no_guest on public.schedules
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy schedules_select on public.schedules
  for select to authenticated
  using (child_id in (select private.my_child_ids()));

create policy schedules_insert on public.schedules
  for insert to authenticated
  with check (
    child_id in (select private.my_editable_child_ids())
    and created_by = (select auth.uid())
  );

create policy schedules_update on public.schedules
  for update to authenticated
  using (child_id in (select private.my_editable_child_ids()))
  with check (child_id in (select private.my_editable_child_ids()));

create policy schedules_delete on public.schedules
  for delete to authenticated
  using (child_id in (select private.my_editable_child_ids()));

-- ---------------------------------------------------------------------------
-- schedule_completions: status per tanggal (pengganti hiddenDates lokal).
-- recorded_by dan recorded_at diisi server, tidak dapat dikirim klien.
-- ---------------------------------------------------------------------------
create table public.schedule_completions (
  schedule_id uuid not null references public.schedules (id) on delete cascade,
  occurrence_date date not null,
  status text not null check (status in ('done', 'skipped')),
  recorded_by uuid default auth.uid() references auth.users (id) on delete set null,
  recorded_at timestamptz not null default now(),
  primary key (schedule_id, occurrence_date)
);

comment on table public.schedule_completions is 'Status jadwal per tanggal. Belum tampil di Riwayat sampai v2.';

create index schedule_completions_recorded_by_idx
  on public.schedule_completions (recorded_by);

create function private.stamp_schedule_completion()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.recorded_by := coalesce((select auth.uid()), new.recorded_by);
  new.recorded_at := pg_catalog.now();
  return new;
end;
$$;

revoke all on function private.stamp_schedule_completion() from public, anon, authenticated;

create trigger schedule_completions_stamp
  before insert or update on public.schedule_completions
  for each row execute function private.stamp_schedule_completion();

alter table public.schedule_completions enable row level security;

revoke all on table public.schedule_completions from public, anon, authenticated;
grant select, delete on table public.schedule_completions to authenticated;
grant insert (schedule_id, occurrence_date, status)
  on table public.schedule_completions to authenticated;
grant update (status) on table public.schedule_completions to authenticated;

create policy schedule_completions_no_guest on public.schedule_completions
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

-- Terlihat bila jadwalnya terlihat (RLS schedules ikut berlaku di subquery).
create policy schedule_completions_select on public.schedule_completions
  for select to authenticated
  using (exists (
    select 1 from public.schedules s
    where s.id = schedule_completions.schedule_id
  ));

create policy schedule_completions_insert on public.schedule_completions
  for insert to authenticated
  with check (
    recorded_by = (select auth.uid())
    and exists (
      select 1 from public.schedules s
      where s.id = schedule_completions.schedule_id
        and s.child_id in (select private.my_editable_child_ids())
    )
  );

create policy schedule_completions_update on public.schedule_completions
  for update to authenticated
  using (exists (
    select 1 from public.schedules s
    where s.id = schedule_completions.schedule_id
      and s.child_id in (select private.my_editable_child_ids())
  ))
  with check (
    recorded_by = (select auth.uid())
    and exists (
      select 1 from public.schedules s
      where s.id = schedule_completions.schedule_id
        and s.child_id in (select private.my_editable_child_ids())
    )
  );

create policy schedule_completions_delete on public.schedule_completions
  for delete to authenticated
  using (exists (
    select 1 from public.schedules s
    where s.id = schedule_completions.schedule_id
      and s.child_id in (select private.my_editable_child_ids())
  ));
