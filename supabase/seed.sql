-- InkuSense · seed konten global v1 (DATABASE_SEED_PLAN.md)
--
-- Isi: 3 kategori, 3 kartu pembuka, susunan pembuka, 30 kartu kata, 3 ungkapan
-- cepat, dan tautan kartu-kategori. TANPA gambar (image_path kosong) dan tanpa
-- data pengguna atau anak.
--
-- Idempoten: aman dijalankan ulang. Kunci: card_categories.slug,
-- communication_cards (card_type, lower(label)) untuk kartu global,
-- card_category_links (card_id, category_id), starter_sequences (starter_key, position).
-- Dijalankan sebagai postgres (melewati RLS). created_by kartu seed = null.

-- 1. Kategori dan pembuka bawaannya ---------------------------------------
insert into public.card_categories (slug, name, default_starter, sort_order, is_active)
values
  ('kebutuhan', 'Kebutuhan', 'mau',    1, true),
  ('kegiatan',  'Kegiatan',  'mau',    2, true),
  ('perasaan',  'Perasaan',  'merasa', 3, true)
on conflict (slug) do update
  set name = excluded.name,
      default_starter = excluded.default_starter,
      sort_order = excluded.sort_order,
      is_active = excluded.is_active;

-- 2. Kartu (pembuka, kata, ungkapan) ---------------------------------------
-- starter_override: null = ikut kategori; 'merasa' / 'none' = pengganti per kartu.
insert into public.communication_cards
  (owner_child_id, card_type, label, spoken_text, starter_override, color_role, icon_name, sort_order, is_active)
values
  -- Kartu pembuka (tidak tampil di grid, tidak ditautkan ke kategori)
  (null, 'starter', 'saya',        null,              null,     'orang',    null,                              1, true),
  (null, 'starter', 'mau',         null,              null,     'aksi',     null,                              2, true),
  (null, 'starter', 'merasa',      null,              null,     'aksi',     null,                              3, true),
  -- Kartu kata; sort_order = urutan tab "Semua" (1-9 mengikuti mockup)
  (null, 'word',    'makan',       null,              null,     'aksi',     'restaurant_outlined',             1, true),
  (null, 'word',    'minum',       null,              null,     'aksi',     'local_drink_outlined',            2, true),
  (null, 'word',    'toilet',      'ke toilet',       null,     'benda',    null,                              3, true),
  (null, 'word',    'mandi',       null,              null,     'aksi',     null,                              4, true),
  (null, 'word',    'bermain',     null,              null,     'aksi',     'toys_outlined',                   5, true),
  (null, 'word',    'tidur',       null,              null,     'aksi',     'nights_stay_outlined',            6, true),
  (null, 'word',    'senang',      null,              null,     'perasaan', 'sentiment_satisfied_outlined',    7, true),
  (null, 'word',    'sedih',       null,              null,     'perasaan', 'sentiment_dissatisfied_outlined', 8, true),
  (null, 'word',    'tolong',      null,              'none',   'sosial',   'help_outline',                    9, true),
  (null, 'word',    'lapar',       null,              'merasa', 'perasaan', null,                             10, true),
  (null, 'word',    'pipis',       null,              null,     'aksi',     null,                             11, true),
  (null, 'word',    'BAB',         'buang air besar', null,     'aksi',     null,                             12, true),
  (null, 'word',    'cuci tangan', null,              null,     'aksi',     null,                             13, true),
  (null, 'word',    'sikat gigi',  null,              null,     'aksi',     null,                             14, true),
  (null, 'word',    'ganti baju',  null,              null,     'aksi',     null,                             15, true),
  (null, 'word',    'istirahat',   null,              null,     'aksi',     null,                             16, true),
  (null, 'word',    'sakit',       null,              'merasa', 'perasaan', 'local_hospital_outlined',        17, true),
  (null, 'word',    'bangun',      null,              null,     'aksi',     'wb_sunny_outlined',              18, true),
  (null, 'word',    'berpakaian',  null,              null,     'aksi',     null,                             19, true),
  (null, 'word',    'sarapan',     null,              null,     'aksi',     'restaurant_outlined',            20, true),
  (null, 'word',    'ke sekolah',  null,              null,     'aksi',     'school_outlined',                21, true),
  (null, 'word',    'belajar',     null,              null,     'aksi',     'menu_book_outlined',             22, true),
  (null, 'word',    'pulang',      null,              null,     'aksi',     null,                             23, true),
  (null, 'word',    'marah',       null,              null,     'perasaan', 'mood_bad_outlined',              24, true),
  (null, 'word',    'takut',       null,              null,     'perasaan', null,                             25, true),
  (null, 'word',    'bingung',     null,              null,     'perasaan', null,                             26, true),
  (null, 'word',    'capek',       null,              null,     'perasaan', null,                             27, true),
  (null, 'word',    'bosan',       null,              null,     'perasaan', null,                             28, true),
  (null, 'word',    'tenang',      null,              null,     'perasaan', null,                             29, true),
  (null, 'word',    'selesai',     null,              'none',   'sosial',   null,                             30, true),
  -- Ungkapan cepat (kalimat utuh, tanpa pembuka)
  (null, 'phrase',  'Saya ingin ditemani',  'Saya ingin ditemani',  'none', 'sosial', null, 1, true),
  (null, 'phrase',  'Saya butuh istirahat', 'Saya butuh istirahat', 'none', 'sosial', null, 2, true),
  (null, 'phrase',  'Tolong bantu saya',    'Tolong bantu saya',    'none', 'sosial', null, 3, true)
on conflict (card_type, lower(label)) where owner_child_id is null do update
  set label = excluded.label,
      spoken_text = excluded.spoken_text,
      starter_override = excluded.starter_override,
      color_role = excluded.color_role,
      icon_name = excluded.icon_name,
      sort_order = excluded.sort_order,
      is_active = excluded.is_active;

-- 3. Susunan pembuka: mau = "saya mau", merasa = "saya merasa" --------------
insert into public.starter_sequences (starter_key, position, card_id)
select s.starter_key, s.position, c.id
from (values
  ('mau',    1::smallint, 'saya'),
  ('mau',    2::smallint, 'mau'),
  ('merasa', 1::smallint, 'saya'),
  ('merasa', 2::smallint, 'merasa')
) as s (starter_key, position, label)
join public.communication_cards c
  on c.owner_child_id is null
 and c.card_type = 'starter'
 and lower(c.label) = lower(s.label)
on conflict (starter_key, position) do update
  set card_id = excluded.card_id;

-- 4. Tautan kartu-kategori dan urutan per tab ------------------------------
insert into public.card_category_links (card_id, category_id, sort_order)
select c.id, k.id, l.sort_order
from (values
  -- Kebutuhan (14)
  ('word', 'lapar',       'kebutuhan',  1),
  ('word', 'makan',       'kebutuhan',  2),
  ('word', 'minum',       'kebutuhan',  3),
  ('word', 'pipis',       'kebutuhan',  4),
  ('word', 'BAB',         'kebutuhan',  5),
  ('word', 'cuci tangan', 'kebutuhan',  6),
  ('word', 'mandi',       'kebutuhan',  7),
  ('word', 'sikat gigi',  'kebutuhan',  8),
  ('word', 'ganti baju',  'kebutuhan',  9),
  ('word', 'istirahat',   'kebutuhan', 10),
  ('word', 'sakit',       'kebutuhan', 11),
  ('word', 'tolong',      'kebutuhan', 12),
  ('word', 'toilet',      'kebutuhan', 13),
  ('word', 'selesai',     'kebutuhan', 14),
  -- Kegiatan (13)
  ('word', 'bangun',      'kegiatan',   1),
  ('word', 'mandi',       'kegiatan',   2),
  ('word', 'sikat gigi',  'kegiatan',   3),
  ('word', 'berpakaian',  'kegiatan',   4),
  ('word', 'sarapan',     'kegiatan',   5),
  ('word', 'ke sekolah',  'kegiatan',   6),
  ('word', 'belajar',     'kegiatan',   7),
  ('word', 'bermain',     'kegiatan',   8),
  ('word', 'makan',       'kegiatan',   9),
  ('word', 'istirahat',   'kegiatan',  10),
  ('word', 'pulang',      'kegiatan',  11),
  ('word', 'tidur',       'kegiatan',  12),
  ('word', 'selesai',     'kegiatan',  13),
  -- Perasaan (9)
  ('word', 'senang',      'perasaan',   1),
  ('word', 'sedih',       'perasaan',   2),
  ('word', 'marah',       'perasaan',   3),
  ('word', 'takut',       'perasaan',   4),
  ('word', 'bingung',     'perasaan',   5),
  ('word', 'capek',       'perasaan',   6),
  ('word', 'bosan',       'perasaan',   7),
  ('word', 'sakit',       'perasaan',   8),
  ('word', 'tenang',      'perasaan',   9),
  -- Ungkapan cepat (tampil di baris ungkapan tab Perasaan)
  ('phrase', 'Saya ingin ditemani',  'perasaan', 1),
  ('phrase', 'Saya butuh istirahat', 'perasaan', 2),
  ('phrase', 'Tolong bantu saya',    'perasaan', 3)
) as l (card_type, label, slug, sort_order)
join public.communication_cards c
  on c.owner_child_id is null
 and c.card_type = l.card_type
 and lower(c.label) = lower(l.label)
join public.card_categories k
  on k.slug = l.slug
on conflict (card_id, category_id) do update
  set sort_order = excluded.sort_order;
