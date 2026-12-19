-- InkuSense v1 · 07 · riwayat komunikasi dan skor IngatKu
--
-- DATABASE_DESIGN.md 6.2. Pengganti riwayat_* (enam tabel lama tidak dibuat).
-- Riwayat tidak diubah: tidak ada UPDATE untuk klien. Tanpa batas 50 baris.

create table public.communication_events (
  id uuid primary key default gen_random_uuid(), -- boleh dibuat klien
  child_id uuid not null references public.child_profiles (id) on delete cascade,
  recorded_by uuid default auth.uid() references auth.users (id) on delete set null,
  kind text not null
    check (kind in ('symbol_sentence', 'tts_text', 'speech_caption', 'sign')),
  text_content text not null
    check (btrim(text_content) <> '' and char_length(text_content) <= 5000),
  sign_mode text check (sign_mode in ('SIBI', 'BISINDO')),
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  constraint communication_events_sign_mode_only_for_sign
    check (sign_mode is null or kind = 'sign')
);

comment on table public.communication_events is 'Riwayat komunikasi anak (SimbolKu, EkspresiKu, CaptionKu, IsyaratKu).';

create index communication_events_child_occurred_idx
  on public.communication_events (child_id, occurred_at desc);
create index communication_events_recorded_by_idx
  on public.communication_events (recorded_by);

alter table public.communication_events enable row level security;

revoke all on table public.communication_events from public, anon, authenticated;
grant select, insert, delete on table public.communication_events to authenticated;

create policy communication_events_no_guest on public.communication_events
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy communication_events_select on public.communication_events
  for select to authenticated
  using (child_id in (select private.my_child_ids()));

create policy communication_events_insert on public.communication_events
  for insert to authenticated
  with check (
    child_id in (select private.my_editable_child_ids())
    and recorded_by = (select auth.uid())
  );

create policy communication_events_delete on public.communication_events
  for delete to authenticated
  using (child_id in (select private.my_editable_child_ids()));

-- ---------------------------------------------------------------------------
-- quiz_attempts: skor IngatKu (bukan komunikasi).
-- ---------------------------------------------------------------------------
create table public.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.child_profiles (id) on delete cascade,
  recorded_by uuid default auth.uid() references auth.users (id) on delete set null,
  score smallint not null check (score between 0 and 100),
  total_questions smallint not null check (total_questions >= 0),
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

comment on table public.quiz_attempts is 'Skor kuis IngatKu per anak.';

create index quiz_attempts_child_occurred_idx
  on public.quiz_attempts (child_id, occurred_at desc);
create index quiz_attempts_recorded_by_idx
  on public.quiz_attempts (recorded_by);

alter table public.quiz_attempts enable row level security;

revoke all on table public.quiz_attempts from public, anon, authenticated;
grant select, insert, delete on table public.quiz_attempts to authenticated;

create policy quiz_attempts_no_guest on public.quiz_attempts
  as restrictive for all to authenticated
  using ((select private.is_registered()))
  with check ((select private.is_registered()));

create policy quiz_attempts_select on public.quiz_attempts
  for select to authenticated
  using (child_id in (select private.my_child_ids()));

create policy quiz_attempts_insert on public.quiz_attempts
  for insert to authenticated
  with check (
    child_id in (select private.my_editable_child_ids())
    and recorded_by = (select auth.uid())
  );

create policy quiz_attempts_delete on public.quiz_attempts
  for delete to authenticated
  using (child_id in (select private.my_editable_child_ids()));
