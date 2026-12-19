-- InkuSense · uji skenario RLS v1 (DATABASE_RLS_MATRIX.md bagian 5)
--
-- HANYA untuk database UJI. Jangan dijalankan di database berisi data asli.
--
-- Cara kerja:
-- * Seluruh uji berada dalam SATU blok DO, jadi satu transaksi.
-- * Akun palsu (email *@rls-test.invalid), profil anak, dan data uji dibuat di
--   dalam blok ini. Tidak ada data anak asli.
-- * Identitas diganti dengan set_config('role') dan set_config('request.jwt.claims'),
--   seperti yang dilakukan PostgREST untuk setiap permintaan.
-- * Blok SELALU diakhiri RAISE EXCEPTION berisi laporan, sehingga semua
--   perubahan (akun palsu, data uji, fungsi bantu) dibatalkan (rollback).
--   Laporan dibaca dari pesan error tersebut: "HASIL UJI RLS ...".
-- * Bila pesan error TIDAK diawali "HASIL UJI RLS", uji gagal di tahap
--   persiapan; pesan itu menyebut penyebabnya. Semua perubahan juga dibatalkan.
--
-- Dijalankan sebagai postgres (pemilik tabel), setelah semua migration
-- diterapkan. Tidak bergantung pada seed.
--
-- Akun: A owner anak X; B owner anak Y (tanpa relasi ke X); C viewer X;
-- D editor X; F viewer X (kontrol hapus pendamping); O operator;
-- G tamu (is_anonymous); N tanpa login (role anon).
--
-- Notasi hasil: ok:<nilai> = perintah berhasil (nilai = hasil SELECT atau jumlah
-- baris DML); err:<SQLSTATE>:<pesan> = ditolak. 42501 = hak/policy RLS menolak.

do $test$
declare
  v_admin text := current_user;
  u_a uuid := gen_random_uuid();
  u_b uuid := gen_random_uuid();
  u_c uuid := gen_random_uuid();
  u_d uuid := gen_random_uuid();
  u_f uuid := gen_random_uuid();
  u_o uuid := gen_random_uuid();
  u_g uuid := gen_random_uuid();
  c_a text; c_b text; c_c text; c_d text; c_f text; c_o text; c_g text; c_g2 text; c_n text;
  x uuid; y uuid;
  card_x uuid; card_y uuid; card_g uuid; card_g_off uuid; card_s uuid;
  sched_x uuid; sched_y uuid;
  k_test uuid;
  r text;
  t text;
  i int;
  v_ok int;
  a_kids uuid[] := '{}';
  t_lama timestamptz := '2026-01-02 08:00:00+07';
  ev_id uuid := gen_random_uuid();
  qa_id uuid := gen_random_uuid();
  v_bad text[];
  v_report text;
  v_pass int;
  v_total int;
  v_tables text[] := array[
    'profiles', 'kontak_pendamping', 'app_operators', 'child_profiles',
    'child_caregivers', 'card_categories', 'communication_cards',
    'card_category_links', 'starter_sequences', 'ingatku_data',
    'tutorial_isyaratku_data', 'isyaratku_kamus', 'schedules',
    'schedule_completions', 'communication_events', 'quiz_attempts'];
begin
  -- -------------------------------------------------------------------------
  -- Alat bantu (dibuat di pg_temp, ikut dibatalkan di akhir)
  -- -------------------------------------------------------------------------
  execute $ddl$
    create temp table rls_results (
      seq int generated always as identity,
      test_id text,
      description text,
      expected text,
      actual text,
      pass boolean
    ) on commit drop
  $ddl$;

  -- Menjalankan satu perintah sebagai role + klaim JWT tertentu, lalu kembali
  -- ke role semula. Mengembalikan 'ok:<nilai>' atau 'err:<SQLSTATE>:<pesan>'.
  execute $ddl$
    create function pg_temp.try_sql(p_role text, p_claims text, p_sql text)
    returns text
    language plpgsql
    as $fn$
    declare
      v_back text := current_user;
      v_val text;
      v_rows bigint;
    begin
      begin
        perform set_config('request.jwt.claims', coalesce(p_claims, ''), true);
        perform set_config('role', p_role, true);
        if p_sql ~* '^\s*(select|with)\M' then
          execute p_sql into v_val;
        else
          execute p_sql;
          get diagnostics v_rows = row_count;
          v_val := v_rows::text;
        end if;
        perform set_config('role', v_back, true);
        perform set_config('request.jwt.claims', '', true);
        return 'ok:' || coalesce(v_val, 'null');
      exception when others then
        -- Perubahan role/klaim di blok ini ikut dibatalkan bersama subtransaksinya.
        return 'err:' || sqlstate || ':' || sqlerrm;
      end;
    end;
    $fn$
  $ddl$;

  -- Mencatat hasil. Harapan: 'ok:<nilai>', 'ok:>0', 'ok:uuid', 'ok', 'err',
  -- 'err:<SQLSTATE>', atau 'msg:<potongan pesan error>'.
  execute $ddl$
    create function pg_temp.expect(p_id text, p_desc text, p_actual text, p_expected text)
    returns boolean
    language plpgsql
    as $fn$
    declare
      v_pass boolean;
    begin
      v_pass := case
        when p_expected = 'ok:>0' then p_actual ~ '^ok:[1-9][0-9]*$'
        when p_expected = 'ok:uuid' then p_actual ~ '^ok:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        when p_expected = 'ok' then p_actual like 'ok:%'
        when p_expected = 'err' then p_actual like 'err:%'
        when p_expected like 'err:%' then p_actual like p_expected || ':%'
        when p_expected like 'msg:%' then p_actual like 'err:%'
                                         and strpos(p_actual, substr(p_expected, 5)) > 0
        else p_actual = p_expected
      end;
      insert into pg_temp.rls_results (test_id, description, expected, actual, pass)
      values (p_id, p_desc, p_expected, left(p_actual, 170), coalesce(v_pass, false));
      return coalesce(v_pass, false);
    end;
    $fn$
  $ddl$;

  c_a := json_build_object('sub', u_a, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_b := json_build_object('sub', u_b, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_c := json_build_object('sub', u_c, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_d := json_build_object('sub', u_d, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_f := json_build_object('sub', u_f, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_o := json_build_object('sub', u_o, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_g := json_build_object('sub', u_g, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', true)::text;
  c_g2 := json_build_object('sub', u_g, 'role', 'authenticated', 'aud', 'authenticated', 'is_anonymous', false)::text;
  c_n := json_build_object('role', 'anon')::text;

  -- -------------------------------------------------------------------------
  -- Persiapan: akun palsu (trigger handle_new_user ikut diuji)
  -- -------------------------------------------------------------------------
  insert into auth.users
    (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
     is_anonymous, created_at, updated_at)
  values
    ('00000000-0000-0000-0000-000000000000', u_a, 'authenticated', 'authenticated',
     'uji-a@rls-test.invalid', '{}', '{"full_name":"Uji A"}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_b, 'authenticated', 'authenticated',
     'uji-b@rls-test.invalid', '{}', '{"name":"Uji B"}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_c, 'authenticated', 'authenticated',
     'uji-c@rls-test.invalid', '{}', '{}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_d, 'authenticated', 'authenticated',
     'uji-d@rls-test.invalid', '{}', '{}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_f, 'authenticated', 'authenticated',
     'uji-f@rls-test.invalid', '{}', '{}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_o, 'authenticated', 'authenticated',
     'uji-o@rls-test.invalid', '{}', '{}', false, now(), now()),
    ('00000000-0000-0000-0000-000000000000', u_g, 'authenticated', 'authenticated',
     null, '{}', '{}', true, now(), now());

  insert into public.app_operators (user_id) values (u_o);

  perform pg_temp.expect('P-01', 'Trigger membuat profiles dari metadata full_name',
    pg_temp.try_sql(v_admin, null, format('select full_name from public.profiles where id = %L', u_a)),
    'ok:Uji A');
  perform pg_temp.expect('P-02', 'Trigger memakai metadata name bila full_name kosong (V-12)',
    pg_temp.try_sql(v_admin, null, format('select full_name from public.profiles where id = %L', u_b)),
    'ok:Uji B');
  perform pg_temp.expect('P-03', 'Tamu tidak mendapat baris profiles (V-10)',
    pg_temp.try_sql(v_admin, null, format('select count(*) from public.profiles where id = %L', u_g)),
    'ok:0');

  -- Konten global uji (sebagai postgres, seperti SQL Editor)
  insert into public.card_categories (slug, name, default_starter, sort_order)
  values ('uji_rls', 'Uji RLS', 'mau', 99) returning id into k_test;
  insert into public.communication_cards (card_type, label, color_role, sort_order)
  values ('word', 'kartu global uji rls', 'aksi', 999) returning id into card_g;
  insert into public.communication_cards (card_type, label, color_role, sort_order, is_active)
  values ('word', 'kartu global nonaktif uji rls', 'aksi', 999, false) returning id into card_g_off;
  insert into public.communication_cards (card_type, label, color_role, sort_order)
  values ('starter', 'pembuka uji rls', 'orang', 999) returning id into card_s;
  insert into public.card_category_links (card_id, category_id, sort_order)
  values (card_g, k_test, 1);

  -- Profil anak lewat RPC
  r := pg_temp.try_sql('authenticated', c_a, $q$select public.create_child_profile('Anak Uji X')::text$q$);
  if not pg_temp.expect('P-04', 'A membuat anak X lewat RPC create_child_profile', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (anak X): %', r;
  end if;
  x := substr(r, 4)::uuid;

  r := pg_temp.try_sql('authenticated', c_b, $q$select public.create_child_profile('Anak Uji Y', 0.5, true)::text$q$);
  if not pg_temp.expect('P-05', 'B membuat anak Y lewat RPC create_child_profile', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (anak Y): %', r;
  end if;
  y := substr(r, 4)::uuid;

  perform pg_temp.expect('P-06', 'RPC membuat relasi owner untuk A',
    pg_temp.try_sql(v_admin, null, format(
      'select role from public.child_caregivers where child_id = %L and user_id = %L', x, u_a)),
    'ok:owner');

  -- Pendamping tambahan untuk X (v1 belum punya undangan; diisi administratif)
  insert into public.child_caregivers (child_id, user_id, role)
  values (x, u_c, 'viewer'), (x, u_d, 'editor'), (x, u_f, 'viewer');

  -- Data anak X oleh A
  perform pg_temp.expect('03-kontrol', 'A mencatat event X (recorded_by otomatis = A)',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'symbol_sentence', 'saya mau makan')$q$, x)),
    'ok:1');

  r := pg_temp.try_sql('authenticated', c_a, format(
    $q$with n as (insert into public.communication_cards (owner_child_id, label, color_role, starter_override) values (%L, 'kartu pribadi X', 'aksi', 'merasa') returning id) select id::text from n$q$, x));
  if not pg_temp.expect('P-07', 'A membuat kartu pribadi X', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (kartu X): %', r;
  end if;
  card_x := substr(r, 4)::uuid;

  r := pg_temp.try_sql('authenticated', c_a, format(
    $q$with n as (insert into public.schedules (child_id, card_id, title, start_date, time_of_day, repeat_rule) values (%L, %L, 'Makan siang', current_date, '12:00', 'daily') returning id) select id::text from n$q$, x, card_g));
  if not pg_temp.expect('P-08', 'A membuat jadwal X dengan kartu global', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (jadwal X): %', r;
  end if;
  sched_x := substr(r, 4)::uuid;

  perform pg_temp.expect('P-09', 'A menandai jadwal X selesai hari ini',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.schedule_completions (schedule_id, occurrence_date, status) values (%L, current_date, 'done')$q$, sched_x)),
    'ok:1');
  perform pg_temp.expect('P-10', 'recorded_by status jadwal diisi server = A',
    pg_temp.try_sql(v_admin, null, format(
      'select (recorded_by = %L)::text from public.schedule_completions where schedule_id = %L', u_a, sched_x)),
    'ok:true');
  perform pg_temp.expect('P-11', 'A mencatat skor IngatKu X',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.quiz_attempts (child_id, score, total_questions) values (%L, 80, 5)', x)),
    'ok:1');
  perform pg_temp.expect('P-12', 'A menambah kontak pendamping sendiri',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.kontak_pendamping (user_id, nama, nomor_telepon, hubungan) values (%L, 'Kontak Uji A', '0800000001', 'Wali')$q$, u_a)),
    'ok:1');

  -- Data anak Y oleh B
  r := pg_temp.try_sql('authenticated', c_b, format(
    $q$with n as (insert into public.communication_cards (owner_child_id, label, color_role) values (%L, 'kartu pribadi Y', 'aksi') returning id) select id::text from n$q$, y));
  if not pg_temp.expect('P-13', 'B membuat kartu pribadi Y', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (kartu Y): %', r;
  end if;
  card_y := substr(r, 4)::uuid;

  r := pg_temp.try_sql('authenticated', c_b, format(
    $q$with n as (insert into public.schedules (child_id, card_id, title, start_date, time_of_day) values (%L, %L, 'Belajar', current_date, '15:00') returning id) select id::text from n$q$, y, card_y));
  if not pg_temp.expect('P-14', 'B membuat jadwal Y dengan kartu pribadi Y', r, 'ok:uuid') then
    raise exception 'Persiapan gagal (jadwal Y): %', r;
  end if;
  sched_y := substr(r, 4)::uuid;

  perform pg_temp.expect('P-15', 'B mencatat event Y',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'tts_text', 'halo')$q$, y)),
    'ok:1');
  perform pg_temp.expect('P-16', 'B menambah kontak pendamping sendiri',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.kontak_pendamping (user_id, nama, nomor_telepon, hubungan) values (%L, 'Kontak Uji B', '0800000002', 'Guru')$q$, u_b)),
    'ok:1');

  -- -------------------------------------------------------------------------
  -- Skenario 1: B membaca/mengubah/menghapus event, anak, kartu pribadi X
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('01a', 'B membaca event X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.communication_events where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('01b', 'B membaca profil anak X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.child_profiles where id = %L', x)), 'ok:0');
  perform pg_temp.expect('01c', 'B membaca kartu pribadi X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.communication_cards where owner_child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('01d', 'B mengubah profil anak X',
    pg_temp.try_sql('authenticated', c_b, format($q$update public.child_profiles set display_name = 'diretas' where id = %L$q$, x)), 'ok:0');
  perform pg_temp.expect('01e', 'B menghapus event X',
    pg_temp.try_sql('authenticated', c_b, format('delete from public.communication_events where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('01f', 'B mengubah kartu pribadi X',
    pg_temp.try_sql('authenticated', c_b, format($q$update public.communication_cards set label = 'diretas' where id = %L$q$, card_x)), 'ok:0');
  perform pg_temp.expect('01g', 'B menghapus kartu pribadi X',
    pg_temp.try_sql('authenticated', c_b, format('delete from public.communication_cards where id = %L', card_x)), 'ok:0');
  perform pg_temp.expect('01h', 'B menghapus profil anak X',
    pg_temp.try_sql('authenticated', c_b, format('delete from public.child_profiles where id = %L', x)), 'ok:0');
  perform pg_temp.expect('01i', 'B membaca skor IngatKu X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.quiz_attempts where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('01j', 'B membaca relasi pendamping X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.child_caregivers where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('01-kontrol-a', 'A (owner) membaca event X',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.communication_events where child_id = %L', x)), 'ok:1');
  perform pg_temp.expect('01-kontrol-b', 'B membaca anak Y miliknya',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.child_profiles where id = %L', y)), 'ok:1');
  perform pg_temp.expect('01-utuh', 'Data X tetap utuh setelah percobaan B (nama, event, kartu)',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select display_name from public.child_profiles where id = %1$L)
              || '/' || (select count(*) from public.communication_events where child_id = %1$L)
              || '/' || (select label from public.communication_cards where id = %2$L)$q$, x, card_x)),
    'ok:Anak Uji X/1/kartu pribadi X');

  -- -------------------------------------------------------------------------
  -- Skenario 2-4
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('02', 'B insert event dengan child_id X',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'tts_text', 'palsu')$q$, x)), 'err:42501');
  perform pg_temp.expect('03', 'A insert event dengan recorded_by = B',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_events (child_id, recorded_by, kind, text_content) values (%L, %L, 'tts_text', 'palsu')$q$, x, u_b)), 'err:42501');
  perform pg_temp.expect('03b', 'A insert skor IngatKu dengan recorded_by = B',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.quiz_attempts (child_id, recorded_by, score, total_questions) values (%L, %L, 50, 4)', x, u_b)), 'err:42501');
  perform pg_temp.expect('04a', 'B insert child_caregivers untuk X (editor)',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.child_caregivers (child_id, user_id, role) values (%L, %L, 'editor')$q$, x, u_b)), 'err:42501');
  perform pg_temp.expect('04b', 'B insert child_caregivers untuk X (owner)',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.child_caregivers (child_id, user_id, role) values (%L, %L, 'owner')$q$, x, u_b)), 'err:42501');

  -- -------------------------------------------------------------------------
  -- Skenario 5: C (viewer) membaca boleh, menulis ditolak
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('05a', 'C membaca event X',
    pg_temp.try_sql('authenticated', c_c, format('select count(*) from public.communication_events where child_id = %L', x)), 'ok:1');
  perform pg_temp.expect('05b', 'C membaca profil anak X',
    pg_temp.try_sql('authenticated', c_c, format('select count(*) from public.child_profiles where id = %L', x)), 'ok:1');
  perform pg_temp.expect('05c', 'C membaca kartu pribadi X',
    pg_temp.try_sql('authenticated', c_c, format('select count(*) from public.communication_cards where id = %L', card_x)), 'ok:1');
  perform pg_temp.expect('05d', 'C membaca jadwal dan status jadwal X',
    pg_temp.try_sql('authenticated', c_c, format(
      'select (select count(*) from public.schedules where id = %1$L) + (select count(*) from public.schedule_completions where schedule_id = %1$L)', sched_x)), 'ok:2');
  perform pg_temp.expect('05e', 'C insert event X',
    pg_temp.try_sql('authenticated', c_c, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'tts_text', 'viewer')$q$, x)), 'err:42501');
  perform pg_temp.expect('05f', 'C mengubah profil anak X',
    pg_temp.try_sql('authenticated', c_c, format($q$update public.child_profiles set display_name = 'viewer' where id = %L$q$, x)), 'ok:0');
  perform pg_temp.expect('05g', 'C menghapus event X',
    pg_temp.try_sql('authenticated', c_c, format('delete from public.communication_events where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('05h', 'C membuat kartu pribadi X',
    pg_temp.try_sql('authenticated', c_c, format(
      $q$insert into public.communication_cards (owner_child_id, label, color_role) values (%L, 'kartu viewer', 'aksi')$q$, x)), 'err:42501');
  perform pg_temp.expect('05i', 'C mengubah kartu pribadi X',
    pg_temp.try_sql('authenticated', c_c, format($q$update public.communication_cards set label = 'viewer' where id = %L$q$, card_x)), 'ok:0');
  perform pg_temp.expect('05j', 'C insert skor IngatKu X',
    pg_temp.try_sql('authenticated', c_c, format(
      'insert into public.quiz_attempts (child_id, score, total_questions) values (%L, 10, 1)', x)), 'err:42501');

  -- -------------------------------------------------------------------------
  -- Skenario 6: D (editor) mengubah role atau menghapus anak X
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('06a', 'D menaikkan dirinya menjadi owner',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$update public.child_caregivers set role = 'owner' where child_id = %L and user_id = %L$q$, x, u_d)), 'err:42501');
  perform pg_temp.expect('06b', 'D mengubah role C',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$update public.child_caregivers set role = 'editor' where child_id = %L and user_id = %L$q$, x, u_c)), 'err:42501');
  perform pg_temp.expect('06c', 'D menghapus profil anak X',
    pg_temp.try_sql('authenticated', c_d, format('delete from public.child_profiles where id = %L', x)), 'ok:0');
  perform pg_temp.expect('06d', 'D mengeluarkan owner A dari X',
    pg_temp.try_sql('authenticated', c_d, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_a)), 'ok:0');
  perform pg_temp.expect('06e', 'D mengeluarkan viewer C dari X (bukan owner)',
    pg_temp.try_sql('authenticated', c_d, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_c)), 'ok:0');
  perform pg_temp.expect('06-kontrol-a', 'D (editor) mencatat event X',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'sign', 'makan')$q$, x)), 'ok:1');
  perform pg_temp.expect('06-kontrol-b', 'D (editor) mengubah pengaturan anak X',
    pg_temp.try_sql('authenticated', c_d, format('update public.child_profiles set tts_rate = 0.4 where id = %L', x)), 'ok:1');
  perform pg_temp.expect('06-kontrol-c', 'D (editor) membuat kartu pribadi X',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$insert into public.communication_cards (owner_child_id, label, color_role) values (%L, 'kartu editor', 'benda')$q$, x)), 'ok:1');
  perform pg_temp.expect('06-utuh', 'Anak X dan owner A tetap ada',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select count(*) from public.child_profiles where id = %1$L) || '/' || (select role from public.child_caregivers where child_id = %1$L and user_id = %2$L)$q$, x, u_a)),
    'ok:1/owner');

  -- -------------------------------------------------------------------------
  -- Skenario 7: A menghapus/menurunkan diri sebagai owner; owner kedua
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('07a', 'A menghapus dirinya sebagai owner X',
    pg_temp.try_sql('authenticated', c_a, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_a)), 'ok:0');
  perform pg_temp.expect('07b', 'A menurunkan dirinya menjadi editor',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$update public.child_caregivers set role = 'editor' where child_id = %L and user_id = %L$q$, x, u_a)), 'err:42501');
  perform pg_temp.expect('07c', 'A menambah B sebagai owner kedua',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.child_caregivers (child_id, user_id, role) values (%L, %L, 'owner')$q$, x, u_b)), 'err:42501');
  perform pg_temp.expect('07d', 'Lapis kedua: hapus owner lewat SQL Editor (melewati RLS)',
    pg_temp.try_sql(v_admin, null, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_a)), 'err:55000');
  perform pg_temp.expect('07e', 'Lapis kedua: owner kedua lewat SQL Editor (unique index)',
    pg_temp.try_sql(v_admin, null, format(
      $q$insert into public.child_caregivers (child_id, user_id, role) values (%L, %L, 'owner')$q$, x, u_b)), 'err:23505');
  perform pg_temp.expect('07f', 'Lapis kedua: menaikkan C menjadi owner kedua lewat SQL Editor',
    pg_temp.try_sql(v_admin, null, format(
      $q$update public.child_caregivers set role = 'owner' where child_id = %L and user_id = %L$q$, x, u_c)), 'err:23505');
  perform pg_temp.expect('07-kontrol-a', 'A (owner) mengeluarkan viewer F',
    pg_temp.try_sql('authenticated', c_a, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_f)), 'ok:1');
  perform pg_temp.expect('07-kontrol-b', 'A (owner) melihat semua pendamping X',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.child_caregivers where child_id = %L', x)), 'ok:3');
  perform pg_temp.expect('07-kontrol-c', 'C (viewer) hanya melihat baris relasinya sendiri',
    pg_temp.try_sql('authenticated', c_c, format('select count(*) from public.child_caregivers where child_id = %L', x)), 'ok:1');

  -- -------------------------------------------------------------------------
  -- Skenario 8: kartu pribadi menjadi global / pindah anak / ganti jenis
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('08a', 'A mengubah kartu pribadi X menjadi global',
    pg_temp.try_sql('authenticated', c_a, format('update public.communication_cards set owner_child_id = null where id = %L', card_x)), 'err:42501');
  perform pg_temp.expect('08b', 'A memindahkan kartu pribadi X ke anak Y',
    pg_temp.try_sql('authenticated', c_a, format('update public.communication_cards set owner_child_id = %L where id = %L', y, card_x)), 'err:42501');
  perform pg_temp.expect('08c', 'A mengubah jenis kartu pribadi menjadi starter',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.communication_cards set card_type = 'starter' where id = %L$q$, card_x)), 'err:42501');
  perform pg_temp.expect('08d', 'A membuat kartu starter pribadi untuk X',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_cards (owner_child_id, card_type, label, color_role) values (%L, 'starter', 'pembuka pribadi', 'orang')$q$, x)), 'err');
  perform pg_temp.expect('08-kontrol', 'A mengubah label kartu pribadi X',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.communication_cards set label = 'kartu pribadi X2' where id = %L$q$, card_x)), 'ok:1');

  -- -------------------------------------------------------------------------
  -- Skenario 9: A (bukan operator) menulis konten global
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('09a', 'A membuat kartu global',
    pg_temp.try_sql('authenticated', c_a,
      $q$insert into public.communication_cards (card_type, label, color_role) values ('word', 'global palsu', 'aksi')$q$), 'err:42501');
  perform pg_temp.expect('09b', 'A mengubah kartu global',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.communication_cards set label = 'diretas' where id = %L$q$, card_g)), 'ok:0');
  perform pg_temp.expect('09c', 'A menghapus kartu global',
    pg_temp.try_sql('authenticated', c_a, format('delete from public.communication_cards where id = %L', card_g)), 'ok:0');
  perform pg_temp.expect('09d', 'A membuat kategori',
    pg_temp.try_sql('authenticated', c_a,
      $q$insert into public.card_categories (slug, name) values ('palsu', 'Palsu')$q$), 'err:42501');
  perform pg_temp.expect('09e', 'A mengubah kategori',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.card_categories set name = 'diretas' where id = %L$q$, k_test)), 'ok:0');
  perform pg_temp.expect('09f', 'A menautkan kartu global ke kategori',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 5)', card_g_off, k_test)), 'err:42501');
  perform pg_temp.expect('09g', 'A menghapus tautan kartu global',
    pg_temp.try_sql('authenticated', c_a, format('delete from public.card_category_links where card_id = %L', card_g)), 'ok:0');
  perform pg_temp.expect('09h', 'A menulis susunan pembuka',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.starter_sequences (starter_key, position, card_id) values ('mau', 5, %L)$q$, card_s)), 'err:42501');
  perform pg_temp.expect('09i', 'A menulis ingatku_data',
    pg_temp.try_sql('authenticated', c_a,
      $q$insert into public.ingatku_data (kategori, nama_objek, deskripsi, gambar_url, pertanyaan, pilihan_a, pilihan_b, pilihan_c, pilihan_d, jawaban_benar) values ('k', 'o', 'd', 'https://contoh.invalid/a.png', 'p', 'a', 'b', 'c', 'd', 'a')$q$), 'err:42501');
  perform pg_temp.expect('09j', 'A menulis tutorial_isyaratku_data',
    pg_temp.try_sql('authenticated', c_a,
      $q$insert into public.tutorial_isyaratku_data (tipe_isyarat, judul) values ('SIBI', 'palsu')$q$), 'err:42501');
  perform pg_temp.expect('09k', 'A menulis isyaratku_kamus',
    pg_temp.try_sql('authenticated', c_a,
      $q$insert into public.isyaratku_kamus (kata) values ('palsuuji')$q$), 'err:42501');
  perform pg_temp.expect('09l', 'A menjadikan dirinya operator',
    pg_temp.try_sql('authenticated', c_a, format('insert into public.app_operators (user_id) values (%L)', u_a)), 'err:42501');
  perform pg_temp.expect('09m', 'A membaca kartu global nonaktif',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.communication_cards where id = %L', card_g_off)), 'ok:0');
  perform pg_temp.expect('09n', 'A membaca daftar operator',
    pg_temp.try_sql('authenticated', c_a, 'select count(*) from public.app_operators'), 'ok:0');
  perform pg_temp.expect('09-kontrol-a', 'O (operator) membuat kartu global',
    pg_temp.try_sql('authenticated', c_o,
      $q$insert into public.communication_cards (card_type, label, color_role) values ('word', 'kartu operator uji rls', 'aksi')$q$), 'ok:1');
  perform pg_temp.expect('09-kontrol-b', 'O mengubah kategori',
    pg_temp.try_sql('authenticated', c_o, format($q$update public.card_categories set name = 'Uji RLS 2' where id = %L$q$, k_test)), 'ok:1');
  perform pg_temp.expect('09-kontrol-c', 'O menautkan kartu global ke kategori',
    pg_temp.try_sql('authenticated', c_o, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 5)', card_g_off, k_test)), 'ok:1');
  perform pg_temp.expect('09-kontrol-d', 'O menulis isyaratku_kamus (kolom identity)',
    pg_temp.try_sql('authenticated', c_o,
      $q$insert into public.isyaratku_kamus (kata) values ('katauji_rls_operator')$q$), 'ok:1');
  perform pg_temp.expect('09-kontrol-e', 'O menulis susunan pembuka dengan kartu starter',
    pg_temp.try_sql('authenticated', c_o, format(
      $q$insert into public.starter_sequences (starter_key, position, card_id) values ('merasa', 5, %L)$q$, card_s)), 'ok:1');
  perform pg_temp.expect('09-kontrol-f', 'O membaca kartu global nonaktif',
    pg_temp.try_sql('authenticated', c_o, format('select count(*) from public.communication_cards where id = %L', card_g_off)), 'ok:1');
  perform pg_temp.expect('09-kontrol-g', 'O membaca baris operatornya sendiri',
    pg_temp.try_sql('authenticated', c_o, 'select count(*) from public.app_operators'), 'ok:1');
  perform pg_temp.expect('09-kontrol-h', 'O menulis ingatku_data',
    pg_temp.try_sql('authenticated', c_o,
      $q$insert into public.ingatku_data (kategori, nama_objek, deskripsi, gambar_url, pertanyaan, pilihan_a, pilihan_b, pilihan_c, pilihan_d, jawaban_benar) values ('uji', 'objek uji rls', 'd', 'https://contoh.invalid/a.png', 'p', 'a', 'b', 'c', 'd', 'a')$q$), 'ok:1');
  perform pg_temp.expect('09-kontrol-i', 'O menulis tutorial_isyaratku_data',
    pg_temp.try_sql('authenticated', c_o,
      $q$insert into public.tutorial_isyaratku_data (tipe_isyarat, judul) values ('SIBI', 'tutorial uji rls')$q$), 'ok:1');

  -- -------------------------------------------------------------------------
  -- Skenario 10: G (tamu) membaca konten boleh; menulis event/kontak ditolak
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('10a', 'G membaca kategori aktif',
    pg_temp.try_sql('authenticated', c_g, format('select count(*) from public.card_categories where id = %L', k_test)), 'ok:1');
  perform pg_temp.expect('10b', 'G membaca kartu global aktif',
    pg_temp.try_sql('authenticated', c_g, format('select count(*) from public.communication_cards where id = %L', card_g)), 'ok:1');
  perform pg_temp.expect('10c', 'G membaca kartu global nonaktif',
    pg_temp.try_sql('authenticated', c_g, format('select count(*) from public.communication_cards where id = %L', card_g_off)), 'ok:0');
  perform pg_temp.expect('10d', 'G membaca tautan kartu global aktif',
    pg_temp.try_sql('authenticated', c_g, format('select count(*) from public.card_category_links where card_id = %L', card_g)), 'ok:1');
  -- Memeriksa baris yang benar-benar ada (ditulis O di 09-kontrol-d/e/h/i),
  -- bukan sekadar "tidak error": policy select using (false) harus gagal di sini.
  perform pg_temp.expect('10e', 'G membaca baris uji di ingatku, tutorial, kamus, dan susunan pembuka',
    pg_temp.try_sql('authenticated', c_g,
      $q$select (select count(*) from public.ingatku_data where nama_objek = 'objek uji rls')
              || '/' || (select count(*) from public.tutorial_isyaratku_data where judul = 'tutorial uji rls')
              || '/' || (select count(*) from public.isyaratku_kamus where kata = 'katauji_rls_operator')
              || '/' || (select count(*) from public.starter_sequences where starter_key = 'merasa' and position = 5)$q$),
    'ok:1/1/1/1');
  perform pg_temp.expect('10f', 'G insert event untuk X',
    pg_temp.try_sql('authenticated', c_g, format(
      $q$insert into public.communication_events (child_id, kind, text_content) values (%L, 'sign', 'tamu')$q$, x)), 'err:42501');
  perform pg_temp.expect('10g', 'G insert kontak pendamping',
    pg_temp.try_sql('authenticated', c_g, format(
      $q$insert into public.kontak_pendamping (user_id, nama, nomor_telepon, hubungan) values (%L, 'Kontak Tamu', '0800000009', 'Lainnya')$q$, u_g)), 'err:42501');
  perform pg_temp.expect('10h', 'G membuat profil anak lewat RPC',
    pg_temp.try_sql('authenticated', c_g, $q$select public.create_child_profile('Anak Tamu')::text$q$), 'err:42501');
  perform pg_temp.expect('10i', 'G membaca data privat (anak, event, jadwal, kontak, profil)',
    pg_temp.try_sql('authenticated', c_g,
      'select (select count(*) from public.child_profiles) + (select count(*) from public.communication_events) + (select count(*) from public.schedules) + (select count(*) from public.kontak_pendamping) + (select count(*) from public.profiles)'), 'ok:0');
  perform pg_temp.expect('10j', 'G membuat kartu global',
    pg_temp.try_sql('authenticated', c_g,
      $q$insert into public.communication_cards (card_type, label, color_role) values ('word', 'kartu tamu', 'aksi')$q$), 'err:42501');

  -- -------------------------------------------------------------------------
  -- Skenario 11: N (anon, belum login) membaca tabel apa pun
  -- -------------------------------------------------------------------------
  v_bad := '{}';
  foreach t in array v_tables loop
    r := pg_temp.try_sql('anon', c_n, format('select count(*) from public.%I', t));
    if r not like 'err:42501:%' then
      v_bad := v_bad || (t || ' -> ' || left(r, 60));
    end if;
  end loop;
  perform pg_temp.expect('11a', 'N membaca 16 tabel aplikasi (harus ditolak semua)',
    case when cardinality(v_bad) = 0 then 'ditolak semua' else array_to_string(v_bad, '; ') end,
    'ditolak semua');
  perform pg_temp.expect('11b', 'N memanggil RPC create_child_profile',
    pg_temp.try_sql('anon', c_n, $q$select public.create_child_profile('Anak Anon')::text$q$), 'err:42501');
  perform pg_temp.expect('11c', 'N memanggil fungsi private.my_child_ids',
    pg_temp.try_sql('anon', c_n, 'select count(*) from private.my_child_ids()'), 'err:42501');
  perform pg_temp.expect('11d', 'N insert kontak pendamping',
    pg_temp.try_sql('anon', c_n,
      $q$insert into public.kontak_pendamping (nama, nomor_telepon, hubungan) values ('anon', '0800', 'Lainnya')$q$), 'err:42501');

  -- -------------------------------------------------------------------------
  -- Skenario 13: A membaca kontak/profil milik B
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('13a', 'A membaca kontak B',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.kontak_pendamping where user_id = %L', u_b)), 'ok:0');
  perform pg_temp.expect('13b', 'A membaca profil B',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.profiles where id = %L', u_b)), 'ok:0');
  perform pg_temp.expect('13c', 'A mengubah kontak B (hanya dengan user_id, seperti kode lama)',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.kontak_pendamping set nama = 'diretas' where user_id = %L$q$, u_b)), 'ok:0');
  perform pg_temp.expect('13d', 'A menghapus kontak B',
    pg_temp.try_sql('authenticated', c_a, format('delete from public.kontak_pendamping where user_id = %L', u_b)), 'ok:0');
  perform pg_temp.expect('13e', 'A membuat kontak atas nama B',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.kontak_pendamping (user_id, nama, nomor_telepon, hubungan) values (%L, 'palsu', '0800', 'Wali')$q$, u_b)), 'err:42501');
  perform pg_temp.expect('13f', 'A mengubah profil B',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.profiles set full_name = 'diretas' where id = %L$q$, u_b)), 'ok:0');
  perform pg_temp.expect('13g', 'A mengubah id profilnya sendiri',
    pg_temp.try_sql('authenticated', c_a, format('update public.profiles set id = %L where id = %L', u_b, u_a)), 'err:42501');
  perform pg_temp.expect('13h', 'A membuat baris profiles',
    pg_temp.try_sql('authenticated', c_a, format('insert into public.profiles (id) values (%L)', gen_random_uuid())), 'err:42501');
  perform pg_temp.expect('13-kontrol-a', 'A membaca kontak dan profil sendiri',
    pg_temp.try_sql('authenticated', c_a, format(
      'select (select count(*) from public.kontak_pendamping) || %L || (select count(*) from public.profiles)', '/')), 'ok:1/1');
  perform pg_temp.expect('13-kontrol-b', 'A mengubah nama dan telepon profil sendiri',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.profiles set full_name = 'Uji A2', phone = '0811' where id = %L$q$, u_a)), 'ok:1');
  perform pg_temp.expect('13-utuh', 'Kontak dan profil B tetap utuh',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select nama from public.kontak_pendamping where user_id = %1$L) || '/' || (select full_name from public.profiles where id = %1$L)$q$, u_b)),
    'ok:Kontak Uji B/Uji B');

  -- -------------------------------------------------------------------------
  -- Skenario 16: A menautkan kartu pribadi anak lain (Y milik B) ke kategori
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('16-kontrol-a', 'B menautkan kartu pribadi Y ke kategori',
    pg_temp.try_sql('authenticated', c_b, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 1)', card_y, k_test)), 'ok:1');
  perform pg_temp.expect('16a', 'A menautkan kartu pribadi Y ke kategori',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 2)', card_y, k_test)), 'err:42501');
  perform pg_temp.expect('16b', 'A menghapus tautan kartu pribadi Y',
    pg_temp.try_sql('authenticated', c_a, format('delete from public.card_category_links where card_id = %L', card_y)), 'ok:0');
  perform pg_temp.expect('16c', 'A membaca tautan kartu pribadi Y',
    pg_temp.try_sql('authenticated', c_a, format('select count(*) from public.card_category_links where card_id = %L', card_y)), 'ok:0');
  perform pg_temp.expect('16d', 'C (viewer X) menautkan kartu pribadi X',
    pg_temp.try_sql('authenticated', c_c, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 3)', card_x, k_test)), 'err:42501');
  perform pg_temp.expect('16-kontrol-b', 'A menautkan kartu pribadi X ke kategori',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 3)', card_x, k_test)), 'ok:1');

  -- -------------------------------------------------------------------------
  -- Skenario 17: C (viewer) membuat/mengubah jadwal atau menandai selesai
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('17a', 'C membuat jadwal X',
    pg_temp.try_sql('authenticated', c_c, format(
      $q$insert into public.schedules (child_id, title, start_date, time_of_day) values (%L, 'viewer', current_date, '08:00')$q$, x)), 'err:42501');
  perform pg_temp.expect('17b', 'C mengubah jadwal X',
    pg_temp.try_sql('authenticated', c_c, format($q$update public.schedules set title = 'viewer' where id = %L$q$, sched_x)), 'ok:0');
  perform pg_temp.expect('17c', 'C menghapus jadwal X',
    pg_temp.try_sql('authenticated', c_c, format('delete from public.schedules where id = %L', sched_x)), 'ok:0');
  perform pg_temp.expect('17d', 'C menandai jadwal X selesai (tanggal baru)',
    pg_temp.try_sql('authenticated', c_c, format(
      $q$insert into public.schedule_completions (schedule_id, occurrence_date, status) values (%L, current_date + 1, 'done')$q$, sched_x)), 'err:42501');
  perform pg_temp.expect('17e', 'C mengubah status jadwal X',
    pg_temp.try_sql('authenticated', c_c, format($q$update public.schedule_completions set status = 'skipped' where schedule_id = %L$q$, sched_x)), 'ok:0');
  perform pg_temp.expect('17f', 'C menghapus status jadwal X',
    pg_temp.try_sql('authenticated', c_c, format('delete from public.schedule_completions where schedule_id = %L', sched_x)), 'ok:0');
  perform pg_temp.expect('17-kontrol-a', 'D (editor) menandai jadwal X dilewati besok',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$insert into public.schedule_completions (schedule_id, occurrence_date, status) values (%L, current_date + 1, 'skipped')$q$, sched_x)), 'ok:1');
  perform pg_temp.expect('17-kontrol-b', 'D (editor) mengubah judul jadwal X',
    pg_temp.try_sql('authenticated', c_d, format($q$update public.schedules set title = 'Makan siang bersama' where id = %L$q$, sched_x)), 'ok:1');
  perform pg_temp.expect('17-kontrol-c', 'D mengubah status hari ini; recorded_by ikut menjadi D',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$with u as (update public.schedule_completions set status = 'skipped' where schedule_id = %L and occurrence_date = current_date returning (recorded_by = %L) as by_d) select string_agg(by_d::text, ',') from u$q$, sched_x, u_d)), 'ok:true');

  -- -------------------------------------------------------------------------
  -- Skenario 18: B membaca jadwal atau status jadwal X
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('18a', 'B membaca jadwal X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.schedules where child_id = %L', x)), 'ok:0');
  perform pg_temp.expect('18b', 'B membaca status jadwal X',
    pg_temp.try_sql('authenticated', c_b, format('select count(*) from public.schedule_completions where schedule_id = %L', sched_x)), 'ok:0');
  perform pg_temp.expect('18c', 'B menandai jadwal X selesai',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.schedule_completions (schedule_id, occurrence_date, status) values (%L, current_date + 2, 'done')$q$, sched_x)), 'err:42501');
  perform pg_temp.expect('18d', 'B membuat jadwal untuk X',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.schedules (child_id, title, start_date, time_of_day) values (%L, 'palsu', current_date, '09:00')$q$, x)), 'err:42501');
  perform pg_temp.expect('18e', 'B membuat jadwal Y memakai kartu pribadi X',
    pg_temp.try_sql('authenticated', c_b, format(
      $q$insert into public.schedules (child_id, card_id, title, start_date, time_of_day) values (%L, %L, 'curang', current_date, '09:00')$q$, y, card_x)), 'err:23514');

  -- -------------------------------------------------------------------------
  -- Aturan data tambahan (constraint dan trigger)
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('T-01', 'Riwayat tidak dapat diubah (tanpa UPDATE)',
    pg_temp.try_sql('authenticated', c_a, format($q$update public.communication_events set text_content = 'ubah' where child_id = %L$q$, x)), 'err:42501');
  perform pg_temp.expect('T-02', 'Kartu pembuka tidak dapat ditautkan ke kategori',
    pg_temp.try_sql('authenticated', c_o, format(
      'insert into public.card_category_links (card_id, category_id, sort_order) values (%L, %L, 9)', card_s, k_test)), 'err:23514');
  perform pg_temp.expect('T-03', 'Ungkapan tanpa starter_override none ditolak',
    pg_temp.try_sql('authenticated', c_o,
      $q$insert into public.communication_cards (card_type, label, spoken_text, color_role) values ('phrase', 'ungkapan uji', 'ungkapan uji', 'sosial')$q$), 'err:23514');
  perform pg_temp.expect('T-04', 'Susunan pembuka dengan kartu bukan starter ditolak',
    pg_temp.try_sql('authenticated', c_o, format(
      $q$insert into public.starter_sequences (starter_key, position, card_id) values ('mau', 4, %L)$q$, card_g)), 'err:23514');
  perform pg_temp.expect('T-05', 'Zona waktu jadwal tidak dikenal ditolak',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.schedules (child_id, title, start_date, time_of_day, timezone) values (%L, 'tz', current_date, '07:00', 'Mars/Olympus')$q$, x)), 'err:22023');
  perform pg_temp.expect('T-06', 'sign_mode hanya untuk kind sign',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_events (child_id, kind, text_content, sign_mode) values (%L, 'tts_text', 'x', 'SIBI')$q$, x)), 'err:23514');
  perform pg_temp.expect('T-07', 'starter_override di luar pilihan ditolak',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_cards (owner_child_id, label, color_role, starter_override) values (%L, 'x', 'aksi', 'ingin')$q$, x)), 'err:23514');
  perform pg_temp.expect('T-08', 'Kartu pribadi tetap dapat ditambah editor dengan pembuka khusus',
    pg_temp.try_sql('authenticated', c_d, format(
      $q$insert into public.communication_cards (owner_child_id, label, color_role, starter_override) values (%L, 'kartu tanpa pembuka', 'sosial', 'none')$q$, x)), 'ok:1');
  perform pg_temp.expect('T-09', 'A mengirim created_by orang lain pada kartu pribadi',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_cards (owner_child_id, label, color_role, created_by) values (%L, 'atribusi palsu', 'aksi', %L)$q$, x, u_b)), 'err:42501');
  perform pg_temp.expect('T-10', 'Klien tidak dapat mengirim recorded_by status jadwal',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.schedule_completions (schedule_id, occurrence_date, status, recorded_by) values (%L, current_date + 3, 'done', %L)$q$, sched_x, u_b)), 'err:42501');

  -- -------------------------------------------------------------------------
  -- Skenario 20: anon / authenticated TRUNCATE
  -- -------------------------------------------------------------------------
  v_bad := '{}';
  foreach t in array v_tables loop
    r := pg_temp.try_sql('authenticated', c_a, format('truncate table public.%I', t));
    if r not like 'err:42501:%' then
      v_bad := v_bad || (t || ' -> ' || left(r, 60));
    end if;
  end loop;
  perform pg_temp.expect('20a', 'authenticated TRUNCATE 16 tabel (harus ditolak semua)',
    case when cardinality(v_bad) = 0 then 'ditolak semua' else array_to_string(v_bad, '; ') end,
    'ditolak semua');
  v_bad := '{}';
  foreach t in array v_tables loop
    r := pg_temp.try_sql('anon', c_n, format('truncate table public.%I', t));
    if r not like 'err:42501:%' then
      v_bad := v_bad || (t || ' -> ' || left(r, 60));
    end if;
  end loop;
  perform pg_temp.expect('20b', 'anon TRUNCATE 16 tabel (harus ditolak semua)',
    case when cardinality(v_bad) = 0 then 'ditolak semua' else array_to_string(v_bad, '; ') end,
    'ditolak semua');

  -- -------------------------------------------------------------------------
  -- Skenario 15: tamu G meningkatkan akun menjadi akun email
  -- -------------------------------------------------------------------------
  update auth.users
     set is_anonymous = false,
         email = 'uji-g@rls-test.invalid',
         raw_user_meta_data = '{"full_name":"Uji G"}'
   where id = u_g;
  perform pg_temp.expect('15a', 'Baris profiles terbentuk setelah tamu meningkatkan akun',
    pg_temp.try_sql(v_admin, null, format('select full_name from public.profiles where id = %L', u_g)), 'ok:Uji G');
  perform pg_temp.expect('15b', 'G (akun baru) membaca profilnya sendiri',
    pg_temp.try_sql('authenticated', c_g2, 'select count(*) from public.profiles'), 'ok:1');
  perform pg_temp.expect('15c', 'G (akun baru) membuat profil anak',
    pg_temp.try_sql('authenticated', c_g2, $q$select public.create_child_profile('Anak Uji G')::text$q$), 'ok:uuid');
  perform pg_temp.expect('15d', 'G (akun baru) tetap tidak melihat anak X',
    pg_temp.try_sql('authenticated', c_g2, format('select count(*) from public.child_profiles where id = %L', x)), 'ok:0');
  perform pg_temp.expect('15e', 'Token tamu lama (is_anonymous true) tetap ditolak untuk data privat',
    pg_temp.try_sql('authenticated', c_g, 'select count(*) from public.child_profiles'), 'ok:0');

  -- -------------------------------------------------------------------------
  -- Skenario 19: batas 10 profil anak per akun
  -- -------------------------------------------------------------------------
  v_ok := 0;
  for i in 2..10 loop
    r := pg_temp.try_sql('authenticated', c_a, format('select public.create_child_profile(%L)::text', 'Anak Uji ' || i));
    if r ~ '^ok:[0-9a-f-]{36}$' then
      v_ok := v_ok + 1;
      a_kids := a_kids || substr(r, 4)::uuid;
    end if;
  end loop;
  perform pg_temp.expect('19-kontrol', 'A membuat anak ke-2 sampai ke-10',
    'ok:' || v_ok, 'ok:9');
  perform pg_temp.expect('19', 'A membuat anak ke-11',
    pg_temp.try_sql('authenticated', c_a, $q$select public.create_child_profile('Anak Uji 11')::text$q$),
    'msg:Batas 10 profil anak');

  -- -------------------------------------------------------------------------
  -- Aturan data tambahan 03C-1b (migration 20261219001000_integrity_fixes).
  -- Memakai anak kedua A (a_kids[1]) agar jumlah data X di skenario 14 tetap.
  -- -------------------------------------------------------------------------
  -- created_at riwayat diisi server; kolom lain yang dibutuhkan klien tetap boleh.
  perform pg_temp.expect('T-12a', 'Klien mengirim created_at pada riwayat komunikasi',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_events (child_id, kind, text_content, created_at) values (%L, 'tts_text', 'waktu palsu', '2020-01-01')$q$, a_kids[1])), 'err:42501');
  perform pg_temp.expect('T-12b', 'Klien mengirim created_at pada skor IngatKu',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.quiz_attempts (child_id, score, total_questions, created_at) values (%L, 50, 4, '2020-01-01')$q$, a_kids[1])), 'err:42501');
  perform pg_temp.expect('T-12-kontrol-a', 'Riwayat komunikasi: id, child_id, recorded_by, occurred_at tetap boleh dikirim',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.communication_events (id, child_id, recorded_by, kind, text_content, sign_mode, occurred_at) values (%L, %L, %L, 'sign', 'makan', 'BISINDO', now() - interval '1 day')$q$, ev_id, a_kids[1], u_a)), 'ok:1');
  perform pg_temp.expect('T-12-kontrol-b', 'Skor IngatKu: id, child_id, recorded_by, occurred_at tetap boleh dikirim',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$insert into public.quiz_attempts (id, child_id, recorded_by, score, total_questions, occurred_at) values (%L, %L, %L, 75, 4, now() - interval '1 day')$q$, qa_id, a_kids[1], u_a)), 'ok:1');
  perform pg_temp.expect('T-12-kontrol-c', 'created_at diisi server; occurred_at kiriman klien tetap',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$select ((select created_at = now() and occurred_at < created_at from public.communication_events where id = %L)
             and (select created_at = now() and occurred_at < created_at from public.quiz_attempts where id = %L))::text$q$, ev_id, qa_id)), 'ok:true');
  -- Kirim ulang event yang sama, seperti upsert ignoreDuplicates (ON CONFLICT DO NOTHING).
  perform pg_temp.expect('T-12-ulang', 'Kirim ulang event yang sama: tidak error dan tidak dobel (baru/total)',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$with ins as (insert into public.communication_events (id, child_id, kind, text_content, sign_mode) values (%1$L, %2$L, 'sign', 'makan', 'BISINDO') on conflict (id) do nothing returning 1)
         select (select count(*) from ins) || '/' || (select count(*) from public.communication_events where id = %1$L)$q$, ev_id, a_kids[1])), 'ok:0/1');

  perform pg_temp.expect('T-13', 'Skor IngatKu dengan total_questions 0 ditolak',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.quiz_attempts (child_id, score, total_questions) values (%L, 0, 0)', a_kids[1])), 'err:23514');
  perform pg_temp.expect('T-13-kontrol', 'Skor IngatKu dengan total_questions 1 diterima',
    pg_temp.try_sql('authenticated', c_a, format(
      'insert into public.quiz_attempts (child_id, score, total_questions) values (%L, 100, 1)', a_kids[1])), 'ok:1');

  -- T-11 (persiapan): status jadwal X yang dicatat D diberi recorded_at lama.
  -- Trigger stempel dimatikan sebentar agar UPDATE persiapan ini tidak ikut
  -- memicunya. Perubahan ini dibatalkan bersama seluruh transaksi uji.
  execute 'alter table public.schedule_completions disable trigger schedule_completions_stamp';
  update public.schedule_completions set recorded_at = t_lama
   where schedule_id = sched_x and recorded_by = u_d;
  execute 'alter table public.schedule_completions enable trigger schedule_completions_stamp';
  perform pg_temp.expect('T-11-kontrol', 'Persiapan: dua status jadwal X dari D memakai recorded_at lama',
    pg_temp.try_sql(v_admin, null, format(
      'select count(*) from public.schedule_completions where schedule_id = %L and recorded_by = %L and recorded_at = %L',
      sched_x, u_d, t_lama)), 'ok:2');

  -- -------------------------------------------------------------------------
  -- Skenario 14: hapus akun (bagian database/dashboard). Bagian Edge Function
  -- BELUM DIUJI (Edge Function delete-account belum dibuat, 03C-5).
  -- -------------------------------------------------------------------------
  perform pg_temp.expect('14a', 'Hapus akun A saat X masih punya C dan D (seperti dashboard/SQL Editor)',
    pg_temp.try_sql(v_admin, null, format('delete from auth.users where id = %L', u_a)),
    'msg:Alihkan kepemilikan');
  perform pg_temp.expect('14a-utuh', 'Setelah penolakan, akun A dan anak X tetap ada',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select count(*) from auth.users where id = %L) || '/' || (select count(*) from public.child_profiles where id = %L)$q$, u_a, x)),
    'ok:1/1');

  perform pg_temp.expect('14b', 'Hapus akun B (satu-satunya pendamping Y)',
    pg_temp.try_sql(v_admin, null, format('delete from auth.users where id = %L', u_b)), 'ok:1');
  perform pg_temp.expect('14b-bersih', 'Anak Y, kartu, jadwal, event, kontak, profil B ikut terhapus',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select count(*) from public.child_profiles where id = %1$L)
              + (select count(*) from public.communication_cards where owner_child_id = %1$L or id = %2$L)
              + (select count(*) from public.schedules where id = %3$L)
              + (select count(*) from public.communication_events where child_id = %1$L)
              + (select count(*) from public.card_category_links where card_id = %2$L)
              + (select count(*) from public.kontak_pendamping where user_id = %4$L)
              + (select count(*) from public.profiles where id = %4$L)
              + (select count(*) from public.child_caregivers where user_id = %4$L)$q$,
      y, card_y, sched_y, u_b)),
    'ok:0');

  perform pg_temp.expect('14c', 'Hapus akun D (editor X)',
    pg_temp.try_sql(v_admin, null, format('delete from auth.users where id = %L', u_d)), 'ok:1');
  perform pg_temp.expect('14c-utuh', 'X tetap ada; event dari D tetap ada dengan recorded_by null',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select count(*) from public.child_profiles where id = %1$L) || '/' ||
               (select count(*) from public.communication_events where child_id = %1$L and recorded_by is null) || '/' ||
               (select count(*) from public.communication_events where child_id = %1$L)$q$, x)),
    'ok:1/1/2');
  -- FK ON DELETE SET NULL tidak boleh mengubah waktu pencatatan.
  perform pg_temp.expect('T-11', 'Setelah akun D dihapus: status jadwal (recorded_by null / recorded_at tetap lama / total)',
    pg_temp.try_sql(v_admin, null, format(
      $q$select count(*) filter (where recorded_by is null) || '/' || count(*) filter (where recorded_at = %2$L) || '/' || count(*)
         from public.schedule_completions where schedule_id = %1$L$q$, sched_x, t_lama)),
    'ok:2/2/2');
  perform pg_temp.expect('T-11-ubah', 'A mengubah status hari ini: recorded_by menjadi A dan recorded_at diperbarui',
    pg_temp.try_sql('authenticated', c_a, format(
      $q$with u as (update public.schedule_completions set status = 'done' where schedule_id = %L and occurrence_date = current_date returning (recorded_by = %L and recorded_at = now()) as ok) select string_agg(ok::text, ',') from u$q$, sched_x, u_a)),
    'ok:true');

  perform pg_temp.expect('07-kontrol-d', 'C (viewer) keluar sendiri dari X',
    pg_temp.try_sql('authenticated', c_c, format(
      'delete from public.child_caregivers where child_id = %L and user_id = %L', x, u_c)), 'ok:1');
  perform pg_temp.expect('14d', 'Hapus akun A setelah A menjadi satu-satunya pendamping',
    pg_temp.try_sql(v_admin, null, format('delete from auth.users where id = %L', u_a)), 'ok:1');
  perform pg_temp.expect('14d-bersih', 'Kesepuluh anak A (X + 9 anak skenario 19) dan seluruh datanya terhapus; konten global tetap',
    pg_temp.try_sql(v_admin, null, format(
      $q$select (select count(*) from public.child_profiles where id = %1$L)
              + (select count(*) from public.child_profiles where id = any(%5$L::uuid[]))
              + (select count(*) from public.child_caregivers where user_id = %2$L)
              + (select count(*) from public.communication_events where child_id = %1$L)
              + (select count(*) from public.schedules where id = %3$L)
              + (select count(*) from public.schedule_completions where schedule_id = %3$L)
              + (select count(*) from public.quiz_attempts where child_id = %1$L)
              + (select count(*) from public.communication_cards where owner_child_id = %1$L)
              + (select count(*) from public.profiles where id = %2$L)
              + (select count(*) from public.kontak_pendamping where user_id = %2$L)
              || '/' || (select count(*) from public.communication_cards where id = %4$L)$q$,
      x, u_a, sched_x, card_g, a_kids)),
    'ok:0/1');
  -- Lapis tambahan: anak tanpa owner berarti data anak tertinggal tanpa pengelola.
  perform pg_temp.expect('14d-yatim', 'Tidak ada profil anak yang tertinggal tanpa owner',
    pg_temp.try_sql(v_admin, null,
      $q$select count(*) from public.child_profiles c where not exists (select 1 from public.child_caregivers cc where cc.child_id = c.id and cc.role = 'owner')$q$),
    'ok:0');

  -- -------------------------------------------------------------------------
  -- Belum dapat diuji di 03C-1 (dicatat, BUKAN dihitung lulus)
  -- -------------------------------------------------------------------------
  insert into pg_temp.rls_results (test_id, description, expected, actual, pass)
  values
    ('12', 'B membaca file child-media milik X', 'ditolak',
     'bucket child-media belum dibuat (v2)', null),
    ('14-edge', 'Hapus akun lewat Edge Function delete-account', 'ditolak dengan pesan jelas',
     'Edge Function belum dibuat (03C-5)', null);

  -- -------------------------------------------------------------------------
  -- Laporan + rollback
  -- -------------------------------------------------------------------------
  select string_agg(
           format('%s | %s | %s | harapan %s | hasil %s',
                  case when pass is null then 'BELUM DIUJI'
                       when pass then 'LULUS' else 'GAGAL' end,
                  test_id, description, expected, actual),
           E'\n' order by seq),
         count(*) filter (where pass),
         count(*) filter (where pass is not null)
    into v_report, v_pass, v_total
    from pg_temp.rls_results;

  raise exception using
    message = format(E'HASIL UJI RLS (transaksi sengaja dibatalkan; dijalankan sebagai %s): %s dari %s lulus, %s belum diuji\n%s',
                     v_admin, v_pass, v_total,
                     (select count(*) from pg_temp.rls_results where pass is null),
                     v_report);
end;
$test$;
