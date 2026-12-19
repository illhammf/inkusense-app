-- InkuSense · pemeriksaan seed konten global (READ-ONLY)
--
-- Jalankan setelah supabase/seed.sql. Menampilkan kalimat yang terbentuk dari
-- pembuka efektif setiap kartu, agar tidak ada "saya mau lapar" atau
-- "saya mau tolong".
--
-- Aturan pembuka efektif (DATABASE_DESIGN.md 14.4):
-- * di tab kategori: starter_override kartu, bila null pakai default_starter kategori;
-- * di tab "Semua": starter_override kartu, bila null pakai default_starter
--   kategori pertama kartu itu (urut card_categories.sort_order).

-- S01 · Jumlah per kategori (harapan: kebutuhan 14 word, kegiatan 13 word,
--       perasaan 9 word + 3 phrase)
select k.slug, c.card_type, count(*) as jumlah
from public.card_category_links l
join public.card_categories k on k.id = l.category_id
join public.communication_cards c on c.id = l.card_id
where c.owner_child_id is null
group by k.sort_order, k.slug, c.card_type
order by k.sort_order, c.card_type desc;

-- S02 · Ringkasan (harapan: 3 starter, 30 word, 3 phrase, 6 kartu di dua kategori,
--       4 baris susunan pembuka, 0 kartu word tanpa kategori)
select
  (select count(*) from public.communication_cards where owner_child_id is null and card_type = 'starter') as starter,
  (select count(*) from public.communication_cards where owner_child_id is null and card_type = 'word') as word,
  (select count(*) from public.communication_cards where owner_child_id is null and card_type = 'phrase') as phrase,
  (select string_agg(label, ', ' order by sort_order) from (
     select c.label, c.sort_order from public.communication_cards c
     join public.card_category_links l on l.card_id = c.id
     where c.owner_child_id is null and c.card_type = 'word'
     group by c.id, c.label, c.sort_order having count(*) > 1) m) as multi_kategori,
  (select count(*) from public.starter_sequences) as susunan_pembuka,
  (select count(*) from public.communication_cards c
    where c.owner_child_id is null and c.card_type = 'word'
      and not exists (select 1 from public.card_category_links l where l.card_id = c.id)) as word_tanpa_kategori;

-- S03 · Kalimat per tab kategori
with seq as (
  select ss.starter_key, string_agg(sc.label, ' ' order by ss.position) as pembuka
  from public.starter_sequences ss
  join public.communication_cards sc on sc.id = ss.card_id
  group by ss.starter_key
)
select k.name as tab,
       l.sort_order as urutan,
       c.card_type,
       c.label,
       coalesce(c.starter_override, k.default_starter) as pembuka_efektif,
       btrim(coalesce(seq.pembuka, '') || ' ' || coalesce(c.spoken_text, c.label)) as kalimat
from public.card_category_links l
join public.card_categories k on k.id = l.category_id
join public.communication_cards c on c.id = l.card_id
left join seq on seq.starter_key = coalesce(c.starter_override, k.default_starter)
where c.owner_child_id is null
order by k.sort_order, c.card_type desc, l.sort_order;

-- S04 · Kalimat di tab "Semua" (hanya kartu word, urut communication_cards.sort_order)
with seq as (
  select ss.starter_key, string_agg(sc.label, ' ' order by ss.position) as pembuka
  from public.starter_sequences ss
  join public.communication_cards sc on sc.id = ss.card_id
  group by ss.starter_key
),
first_cat as (
  select distinct on (l.card_id) l.card_id, k.default_starter
  from public.card_category_links l
  join public.card_categories k on k.id = l.category_id
  order by l.card_id, k.sort_order
)
select c.sort_order as urutan,
       c.label,
       coalesce(c.starter_override, f.default_starter, 'mau') as pembuka_efektif,
       btrim(coalesce(seq.pembuka, '') || ' ' || coalesce(c.spoken_text, c.label)) as kalimat
from public.communication_cards c
left join first_cat f on f.card_id = c.id
left join seq on seq.starter_key = coalesce(c.starter_override, f.default_starter, 'mau')
where c.owner_child_id is null and c.card_type = 'word' and c.is_active
order by c.sort_order;
