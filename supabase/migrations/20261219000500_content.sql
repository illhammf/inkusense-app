-- InkuSense v1 · 05 · konten: kategori, kartu, tautan, pembuka, konten referensi
--
-- DATABASE_DESIGN.md 6.3 dan 14. Konten hanya untuk role authenticated
-- (termasuk tamu yang sudah sign-in); role anon tidak mendapat hak (V-14).
-- Konten global ditulis operator (app_operators); kartu pribadi anak ditulis
-- owner/editor anak tersebut.

-- ---------------------------------------------------------------------------
-- card_categories. "Semua" bukan baris, hanya tampilan.
-- default_starter: pembuka bawaan tab (mau = "saya mau", merasa = "saya merasa",
-- none = tanpa pembuka).
-- ---------------------------------------------------------------------------
create table public.card_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique
    check (slug ~ '^[a-z][a-z0-9_]{0,39}$'),
  name text not null
    check (btrim(name) <> '' and char_length(name) <= 40),
  default_starter text not null default 'none'
    check (default_starter in ('mau', 'merasa', 'none')),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.card_categories is 'Tab kategori kartu. default_starter = pembuka bawaan tab.';

create trigger card_categories_set_updated_at
  before update on public.card_categories
  for each row execute function private.set_updated_at();

alter table public.card_categories enable row level security;

revoke all on table public.card_categories from public, anon, authenticated;
grant select, insert, update, delete on table public.card_categories to authenticated;

create policy card_categories_select on public.card_categories
  for select to authenticated
  using (is_active or (select private.is_operator()));

create policy card_categories_insert on public.card_categories
  for insert to authenticated
  with check ((select private.is_operator()));

create policy card_categories_update on public.card_categories
  for update to authenticated
  using ((select private.is_operator()))
  with check ((select private.is_operator()));

create policy card_categories_delete on public.card_categories
  for delete to authenticated
  using ((select private.is_operator()));

-- ---------------------------------------------------------------------------
-- communication_cards: kartu global (owner_child_id null) dan kartu pribadi anak.
-- starter_override: null = ikut default_starter kategori; mau/merasa/none = kartu
-- ini selalu memakai pembuka tersebut (contoh: lapar -> merasa, tolong -> none).
-- ---------------------------------------------------------------------------
create table public.communication_cards (
  id uuid primary key default gen_random_uuid(),
  owner_child_id uuid references public.child_profiles (id) on delete cascade,
  card_type text not null default 'word'
    check (card_type in ('word', 'phrase', 'starter')),
  label text not null
    check (btrim(label) <> '' and char_length(label) <= 60),
  spoken_text text
    check (spoken_text is null or (btrim(spoken_text) <> '' and char_length(spoken_text) <= 200)),
  starter_override text
    check (starter_override in ('mau', 'merasa', 'none')),
  color_role text not null
    check (color_role in ('orang', 'aksi', 'perasaan', 'sosial', 'benda')),
  image_path text
    check (image_path is null or (btrim(image_path) <> '' and char_length(image_path) <= 300)),
  icon_name text
    check (icon_name is null or (btrim(icon_name) <> '' and char_length(icon_name) <= 60)),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_by uuid default auth.uid() references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Ungkapan cepat diucapkan sebagai kalimat utuh, tanpa pembuka.
  -- "is not distinct from" agar starter_override null tidak lolos (CHECK meloloskan NULL).
  constraint communication_cards_phrase_rules
    check (card_type <> 'phrase'
           or (spoken_text is not null and starter_override is not distinct from 'none')),
  -- Kartu pembuka selalu global dan tidak punya pembuka sendiri.
  constraint communication_cards_starter_rules
    check (card_type <> 'starter' or (owner_child_id is null and starter_override is null))
);

comment on table public.communication_cards is 'Kartu AAC global (owner_child_id null) dan pribadi anak. Warna disimpan sebagai peran.';
comment on column public.communication_cards.starter_override is 'null = ikut default_starter kategori; mau/merasa/none = pembuka khusus kartu ini.';

create index communication_cards_owner_sort_idx
  on public.communication_cards (owner_child_id, sort_order);

-- Kartu global unik per jenis + label (juga kunci seed idempoten).
create unique index communication_cards_global_label_key
  on public.communication_cards (card_type, lower(label))
  where owner_child_id is null;

create index communication_cards_created_by_idx
  on public.communication_cards (created_by);

create trigger communication_cards_set_updated_at
  before update on public.communication_cards
  for each row execute function private.set_updated_at();

alter table public.communication_cards enable row level security;

revoke all on table public.communication_cards from public, anon, authenticated;
grant select, insert, delete on table public.communication_cards to authenticated;
-- Tanpa owner_child_id, card_type, created_by: kartu pribadi tidak bisa dijadikan
-- global, dipindah ke anak lain, atau diubah jenisnya (skenario 8).
grant update (label, spoken_text, starter_override, color_role, image_path,
              icon_name, sort_order, is_active)
  on table public.communication_cards to authenticated;

create policy communication_cards_select on public.communication_cards
  for select to authenticated
  using (
    (owner_child_id is null and (is_active or (select private.is_operator())))
    or owner_child_id in (select private.my_child_ids())
  );

create policy communication_cards_insert on public.communication_cards
  for insert to authenticated
  with check (
    (select private.is_registered())
    and created_by = (select auth.uid())
    and (
      (owner_child_id is null and (select private.is_operator()))
      or (owner_child_id in (select private.my_editable_child_ids())
          and card_type <> 'starter')
    )
  );

create policy communication_cards_update on public.communication_cards
  for update to authenticated
  using (
    (select private.is_registered())
    and (
      (owner_child_id is null and (select private.is_operator()))
      or owner_child_id in (select private.my_editable_child_ids())
    )
  )
  with check (
    (select private.is_registered())
    and (
      (owner_child_id is null and (select private.is_operator()))
      or owner_child_id in (select private.my_editable_child_ids())
    )
  );

create policy communication_cards_delete on public.communication_cards
  for delete to authenticated
  using (
    (select private.is_registered())
    and (
      (owner_child_id is null and (select private.is_operator()))
      or owner_child_id in (select private.my_editable_child_ids())
    )
  );

-- ---------------------------------------------------------------------------
-- card_category_links: satu kartu di beberapa kategori, urutan per kategori.
-- Akses mengikuti kartu yang ditautkan (skenario 16).
-- ---------------------------------------------------------------------------
create table public.card_category_links (
  card_id uuid not null references public.communication_cards (id) on delete cascade,
  category_id uuid not null references public.card_categories (id) on delete restrict,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  primary key (card_id, category_id)
);

comment on table public.card_category_links is 'Kartu <-> kategori, berurutan. Kartu pembuka tidak ditautkan.';

create index card_category_links_category_sort_idx
  on public.card_category_links (category_id, sort_order);

-- Kartu pembuka tidak ditautkan ke kategori. Bukan SECURITY DEFINER: kartu
-- dibaca dengan hak pemanggil.
create function private.check_card_category_link()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (
    select 1 from public.communication_cards c
    where c.id = new.card_id and c.card_type = 'starter'
  ) then
    raise exception 'Kartu pembuka tidak dapat ditautkan ke kategori'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function private.check_card_category_link() from public, anon, authenticated;

create trigger card_category_links_check
  before insert or update on public.card_category_links
  for each row execute function private.check_card_category_link();

alter table public.card_category_links enable row level security;

revoke all on table public.card_category_links from public, anon, authenticated;
-- Tanpa UPDATE: urutan diubah dengan hapus lalu tambah.
grant select, insert, delete on table public.card_category_links to authenticated;

create policy card_category_links_select on public.card_category_links
  for select to authenticated
  using (exists (
    select 1 from public.communication_cards c
    where c.id = card_category_links.card_id
  ));

create policy card_category_links_insert on public.card_category_links
  for insert to authenticated
  with check (
    (select private.is_registered())
    and exists (
      select 1 from public.communication_cards c
      where c.id = card_category_links.card_id
        and (
          (c.owner_child_id is null and (select private.is_operator()))
          or c.owner_child_id in (select private.my_editable_child_ids())
        )
    )
  );

create policy card_category_links_delete on public.card_category_links
  for delete to authenticated
  using (
    (select private.is_registered())
    and exists (
      select 1 from public.communication_cards c
      where c.id = card_category_links.card_id
        and (
          (c.owner_child_id is null and (select private.is_operator()))
          or c.owner_child_id in (select private.my_editable_child_ids())
        )
    )
  );

-- ---------------------------------------------------------------------------
-- starter_sequences: susunan kartu untuk setiap pembuka.
-- mau = [saya, mau]; merasa = [saya, merasa]. Menggantikan category_starters.
-- ---------------------------------------------------------------------------
create table public.starter_sequences (
  starter_key text not null check (starter_key in ('mau', 'merasa')),
  position smallint not null check (position between 1 and 5),
  card_id uuid not null references public.communication_cards (id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (starter_key, position)
);

comment on table public.starter_sequences is 'Kartu pembuka per kunci pembuka (mau, merasa), berurutan.';

create index starter_sequences_card_idx
  on public.starter_sequences (card_id);

create trigger starter_sequences_set_updated_at
  before update on public.starter_sequences
  for each row execute function private.set_updated_at();

-- Kartu dalam susunan pembuka harus kartu global berjenis starter.
create function private.check_starter_sequence()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.communication_cards c
    where c.id = new.card_id
      and c.card_type = 'starter'
      and c.owner_child_id is null
  ) then
    raise exception 'Susunan pembuka hanya boleh berisi kartu pembuka global'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function private.check_starter_sequence() from public, anon, authenticated;

create trigger starter_sequences_check
  before insert or update on public.starter_sequences
  for each row execute function private.check_starter_sequence();

alter table public.starter_sequences enable row level security;

revoke all on table public.starter_sequences from public, anon, authenticated;
grant select, insert, update, delete on table public.starter_sequences to authenticated;

create policy starter_sequences_select on public.starter_sequences
  for select to authenticated
  using (true);

create policy starter_sequences_insert on public.starter_sequences
  for insert to authenticated
  with check ((select private.is_operator()));

create policy starter_sequences_update on public.starter_sequences
  for update to authenticated
  using ((select private.is_operator()))
  with check ((select private.is_operator()));

create policy starter_sequences_delete on public.starter_sequences
  for delete to authenticated
  using ((select private.is_operator()));

-- ---------------------------------------------------------------------------
-- Konten referensi (nama kolom mengikuti kode aplikasi).
-- ---------------------------------------------------------------------------
create table public.ingatku_data (
  id bigint generated by default as identity primary key,
  kategori text not null check (btrim(kategori) <> ''),
  nama_objek text not null check (btrim(nama_objek) <> ''),
  deskripsi text not null check (btrim(deskripsi) <> ''),
  cara_penggunaan text,
  gambar_url text not null check (btrim(gambar_url) <> ''),
  pertanyaan text not null check (btrim(pertanyaan) <> ''),
  pilihan_a text not null check (btrim(pilihan_a) <> ''),
  pilihan_b text not null check (btrim(pilihan_b) <> ''),
  pilihan_c text not null check (btrim(pilihan_c) <> ''),
  pilihan_d text not null check (btrim(pilihan_d) <> ''),
  jawaban_benar text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Kuis membandingkan teks jawaban dengan teks pilihan.
  constraint ingatku_data_jawaban_valid
    check (jawaban_benar in (pilihan_a, pilihan_b, pilihan_c, pilihan_d))
);

create table public.tutorial_isyaratku_data (
  id bigint generated by default as identity primary key,
  tipe_isyarat text not null check (tipe_isyarat in ('SIBI', 'BISINDO')),
  judul text not null check (btrim(judul) <> ''),
  image_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index tutorial_isyaratku_data_tipe_idx
  on public.tutorial_isyaratku_data (tipe_isyarat, id);

create table public.isyaratku_kamus (
  id bigint generated by default as identity primary key,
  kata text not null unique check (btrim(kata) <> ''),
  created_at timestamptz not null default now()
);

create trigger ingatku_data_set_updated_at
  before update on public.ingatku_data
  for each row execute function private.set_updated_at();

create trigger tutorial_isyaratku_data_set_updated_at
  before update on public.tutorial_isyaratku_data
  for each row execute function private.set_updated_at();

alter table public.ingatku_data enable row level security;
alter table public.tutorial_isyaratku_data enable row level security;
alter table public.isyaratku_kamus enable row level security;

revoke all on table public.ingatku_data from public, anon, authenticated;
revoke all on table public.tutorial_isyaratku_data from public, anon, authenticated;
revoke all on table public.isyaratku_kamus from public, anon, authenticated;
grant select, insert, update, delete on table public.ingatku_data to authenticated;
grant select, insert, update, delete on table public.tutorial_isyaratku_data to authenticated;
grant select, insert, update, delete on table public.isyaratku_kamus to authenticated;

-- Sequence identity tidak perlu hak untuk klien.
revoke all on sequence public.ingatku_data_id_seq from public, anon, authenticated;
revoke all on sequence public.tutorial_isyaratku_data_id_seq from public, anon, authenticated;
revoke all on sequence public.isyaratku_kamus_id_seq from public, anon, authenticated;

create policy ingatku_data_select on public.ingatku_data
  for select to authenticated using (true);
create policy ingatku_data_insert on public.ingatku_data
  for insert to authenticated with check ((select private.is_operator()));
create policy ingatku_data_update on public.ingatku_data
  for update to authenticated
  using ((select private.is_operator()))
  with check ((select private.is_operator()));
create policy ingatku_data_delete on public.ingatku_data
  for delete to authenticated using ((select private.is_operator()));

create policy tutorial_isyaratku_data_select on public.tutorial_isyaratku_data
  for select to authenticated using (true);
create policy tutorial_isyaratku_data_insert on public.tutorial_isyaratku_data
  for insert to authenticated with check ((select private.is_operator()));
create policy tutorial_isyaratku_data_update on public.tutorial_isyaratku_data
  for update to authenticated
  using ((select private.is_operator()))
  with check ((select private.is_operator()));
create policy tutorial_isyaratku_data_delete on public.tutorial_isyaratku_data
  for delete to authenticated using ((select private.is_operator()));

create policy isyaratku_kamus_select on public.isyaratku_kamus
  for select to authenticated using (true);
create policy isyaratku_kamus_insert on public.isyaratku_kamus
  for insert to authenticated with check ((select private.is_operator()));
create policy isyaratku_kamus_update on public.isyaratku_kamus
  for update to authenticated
  using ((select private.is_operator()))
  with check ((select private.is_operator()));
create policy isyaratku_kamus_delete on public.isyaratku_kamus
  for delete to authenticated using ((select private.is_operator()));
