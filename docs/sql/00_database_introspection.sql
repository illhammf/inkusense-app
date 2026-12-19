-- =====================================================================
-- InkuSense — Inspeksi database (Tahap 03B)
-- =====================================================================
-- READ-ONLY. Semua query hanya SELECT dari katalog PostgreSQL / Supabase.
-- Tidak ada CREATE, ALTER, DROP, INSERT, UPDATE, DELETE, TRUNCATE,
-- GRANT, REVOKE, atau pemanggilan fungsi yang mengubah data.
--
-- Cara pakai: jalankan SATU query sekali jalan (blok teksnya, lalu Run).
-- SQL Editor hanya menampilkan hasil statement terakhir bila banyak
-- statement dijalankan sekaligus. Panduan lengkap: docs/sql/README.md
--
-- Yang SENGAJA tidak diambil:
--   * isi tabel aplikasi, email, nama, atau data pribadi pengguna
--     (Q20–Q21 hanya menghitung jumlah);
--   * isi fungsi dan argumen trigger (dapat memuat key webhook);
--   * vault, cron.job, pengaturan database (dapat memuat secret).
--
-- "Schema aplikasi" = semua schema selain milik PostgreSQL/Supabase:
--   pg_*, information_schema, auth, storage, realtime, _realtime,
--   supabase_functions, supabase_migrations, extensions, graphql,
--   graphql_public, pgsodium, pgsodium_masks, vault, net, cron,
--   pgbouncer, _analytics, pgtle, topology, tiger, tiger_data.
-- Q03 tetap menampilkan SEMUA schema, termasuk yang dikecualikan.
-- =====================================================================


-- Q01. Ringkasan satu baris: jumlah objek penting.
--      Jika semua kolom "app_*" bernilai 0, schema aplikasi kosong.
select
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r', 'p')
      and n.nspname !~ '^pg_'
      and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
  ) as app_tables,
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r', 'p') and not c.relrowsecurity
      and n.nspname !~ '^pg_'
      and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
  ) as app_tables_without_rls,
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('v', 'm')
      and n.nspname !~ '^pg_'
      and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
  ) as app_views,
  (select count(*) from pg_policies
    where schemaname !~ '^pg_'
      and schemaname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
  ) as app_policies,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname !~ '^pg_'
      and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  ) as app_functions,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where p.prosecdef
      and n.nspname !~ '^pg_'
      and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  ) as app_security_definer_functions,
  (select count(*) from pg_trigger t
    where not t.tgisinternal and t.tgrelid = 'auth.users'::regclass
  ) as triggers_on_auth_users,
  (select count(*) from storage.buckets) as storage_buckets,
  (select count(*) from pg_policies where schemaname = 'storage') as storage_policies,
  (select count(*) from pg_event_trigger) as event_triggers,
  (select count(*) from pg_extension) as extensions;


-- Q02. Versi PostgreSQL dan zona waktu server.
select
  current_setting('server_version') as postgres_version,
  current_setting('TimeZone')       as server_timezone,
  current_user                      as running_as;


-- Q03. Semua schema beserta jumlah tabel, view, dan sequence.
select
  n.nspname                                              as schema,
  pg_get_userbyid(n.nspowner)                            as owner,
  count(c.oid) filter (where c.relkind in ('r', 'p'))    as tables,
  count(c.oid) filter (where c.relkind in ('v', 'm'))    as views,
  count(c.oid) filter (where c.relkind = 'S')            as sequences
from pg_namespace n
left join pg_class c on c.relnamespace = n.oid
where n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
group by n.nspname, n.nspowner
order by n.nspname;


-- Q04. Tabel dan view di schema aplikasi + status RLS.
--      est_rows = perkiraan statistik PostgreSQL (bukan isi tabel).
select
  n.nspname as schema,
  c.relname as name,
  case c.relkind
    when 'r' then 'table' when 'p' then 'partitioned table'
    when 'v' then 'view'  when 'm' then 'materialized view'
    when 'f' then 'foreign table' end            as kind,
  c.relrowsecurity                               as rls_enabled,
  c.relforcerowsecurity                          as rls_forced,
  c.reltuples::bigint                            as est_rows,
  pg_get_userbyid(c.relowner)                    as owner,
  coalesce(c.reloptions::text, '')               as options   -- mis. security_invoker untuk view
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where c.relkind in ('r', 'p', 'v', 'm', 'f')
  and n.nspname !~ '^pg_'
  and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2;


-- Q05. Kolom: tipe data, nullable, default, identity/generated.
select
  table_schema, table_name, ordinal_position as pos, column_name,
  case when data_type = 'USER-DEFINED' then udt_name else data_type end as data_type,
  character_maximum_length as max_len,
  is_nullable, column_default, is_identity, is_generated
from information_schema.columns
where table_schema !~ '^pg_'
  and table_schema not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by table_schema, table_name, ordinal_position;


-- Q06. Constraint: PRIMARY KEY, FOREIGN KEY, UNIQUE, CHECK, EXCLUDE.
select
  n.nspname          as schema,
  c.conrelid::regclass as table_name,
  c.conname          as constraint_name,
  case c.contype
    when 'p' then 'PRIMARY KEY' when 'f' then 'FOREIGN KEY'
    when 'u' then 'UNIQUE' when 'c' then 'CHECK'
    when 'x' then 'EXCLUDE' else c.contype::text end as type,
  pg_get_constraintdef(c.oid) as definition
from pg_constraint c
join pg_namespace n on n.oid = c.connamespace
where c.conrelid <> 0
  and n.nspname !~ '^pg_'
  and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 4, 3;


-- Q07. Semua foreign key yang mengarah ke auth.users, dari schema MANA PUN
--      (termasuk storage). Menentukan apa yang terjadi saat akun dihapus.
select
  c.conrelid::regclass as from_table,
  c.conname            as constraint_name,
  case c.confdeltype
    when 'a' then 'NO ACTION' when 'r' then 'RESTRICT' when 'c' then 'CASCADE'
    when 'n' then 'SET NULL'  when 'd' then 'SET DEFAULT' end as on_delete,
  pg_get_constraintdef(c.oid) as definition
from pg_constraint c
where c.contype = 'f' and c.confrelid = 'auth.users'::regclass
order by 1, 2;


-- Q08. Index di schema aplikasi.
select schemaname as schema, tablename as table_name, indexname, indexdef
from pg_indexes
where schemaname !~ '^pg_'
  and schemaname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 3;


-- Q09. RLS policy di schema aplikasi.
select
  schemaname as schema, tablename as table_name, policyname,
  permissive, roles, cmd, qual as using_expr, with_check
from pg_policies
where schemaname !~ '^pg_'
  and schemaname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 3;


-- Q10. Hak akses efektif role anon dan authenticated per tabel/view.
--      Hak ini berlaku SEBELUM RLS; tabel tanpa RLS + hak SELECT = terbuka.
select
  n.nspname as schema, c.relname as name, r.rolname as role,
  has_table_privilege(r.rolname, c.oid, 'SELECT')          as can_select,
  has_table_privilege(r.rolname, c.oid, 'INSERT')          as can_insert,
  has_any_column_privilege(r.rolname, c.oid, 'UPDATE')     as can_update_some_column,
  has_table_privilege(r.rolname, c.oid, 'DELETE')          as can_delete,
  has_table_privilege(r.rolname, c.oid, 'TRUNCATE')        as can_truncate
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join (values ('anon'), ('authenticated')) as r(rolname)
where c.relkind in ('r', 'p', 'v', 'm', 'f')
  and n.nspname !~ '^pg_'
  and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 3;


-- Q11. Default privileges: hak yang otomatis diberikan pada objek BARU.
--      Menentukan apakah tabel baru langsung bisa diakses anon/authenticated.
select
  pg_get_userbyid(d.defaclrole)            as objects_created_by,
  coalesce(n.nspname, '(semua schema)')    as schema,
  case d.defaclobjtype
    when 'r' then 'table' when 'S' then 'sequence' when 'f' then 'function'
    when 'T' then 'type'  when 'n' then 'schema' end as object_type,
  d.defaclacl::text                        as default_privileges
from pg_default_acl d
left join pg_namespace n on n.oid = d.defaclnamespace
order by 1, 2, 3;


-- Q12. Fungsi di schema aplikasi (tanpa isi fungsi).
--      Fungsi milik extension dikecualikan.
--      body_mentions_possible_secret = TRUE berarti isi fungsi memuat kata
--      seperti "secret"/"service_role"/"bearer". JANGAN salin isinya;
--      cukup laporkan nama fungsinya.
select
  n.nspname as schema,
  p.proname as name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  pg_get_function_result(p.oid)             as returns,
  l.lanname                                 as language,
  case p.prokind when 'f' then 'function' when 'p' then 'procedure'
                 when 'a' then 'aggregate' when 'w' then 'window' end as kind,
  p.prosecdef                               as security_definer,
  p.proconfig                               as settings,      -- mis. search_path
  pg_get_userbyid(p.proowner)               as owner,
  has_function_privilege('anon', p.oid, 'EXECUTE')          as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  p.prosrc ~* '(service_role|secret|api[_-]?key|bearer|password|eyJ)' as body_mentions_possible_secret
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_language  l on l.oid = p.prolang
where n.nspname !~ '^pg_'
  and n.nspname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
  and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
order by 1, 2;


-- Q13. Trigger pada tabel aplikasi, auth, dan storage.
--      Argumen trigger TIDAK ditampilkan (webhook dapat menyimpan key di sana).
select
  n.nspname                     as schema,
  c.relname                     as table_name,
  t.tgname                      as trigger_name,
  case when t.tgtype & 2 = 2 then 'BEFORE'
       when t.tgtype & 64 = 64 then 'INSTEAD OF' else 'AFTER' end as timing,
  concat_ws(' OR ',
    case when t.tgtype & 4  = 4  then 'INSERT'   end,
    case when t.tgtype & 8  = 8  then 'DELETE'   end,
    case when t.tgtype & 16 = 16 then 'UPDATE'   end,
    case when t.tgtype & 32 = 32 then 'TRUNCATE' end) as events,
  case when t.tgtype & 1 = 1 then 'ROW' else 'STATEMENT' end as level,
  t.tgfoid::regproc             as function_called,
  case t.tgenabled when 'O' then 'enabled' when 'D' then 'disabled'
                   when 'R' then 'replica' when 'A' then 'always' end as status
from pg_trigger t
join pg_class c     on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where not t.tgisinternal
  and n.nspname !~ '^pg_'
  and n.nspname not in ('information_schema','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 3;


-- Q14. Event trigger (berjalan saat DDL, mis. otomatis mengaktifkan RLS).
select evtname, evtevent, evtfoid::regproc as function_called, evtenabled, evttags
from pg_event_trigger
order by 1;


-- Q15. Extension yang terpasang.
select e.extname, e.extversion, n.nspname as schema
from pg_extension e
join pg_namespace n on n.oid = e.extnamespace
order by 1;


-- Q16. Storage bucket (konfigurasi saja).
select id, name, public, file_size_limit, allowed_mime_types, created_at
from storage.buckets
order by name;


-- Q17. Jumlah file per bucket (tanpa nama file).
select bucket_id, count(*) as objects
from storage.objects
group by bucket_id
order by bucket_id;


-- Q18. RLS policy pada Storage.
select tablename as table_name, policyname, permissive, roles, cmd,
       qual as using_expr, with_check
from pg_policies
where schemaname = 'storage'
order by 1, 2;


-- Q19. Versi migration skema Auth (petunjuk versi layanan Auth).
select max(version) as latest_auth_migration
from auth.schema_migrations;


-- Q20. Jumlah akun Auth (agregat saja; tidak ada email/ID).
--      Bila error "column does not exist", lewati dan catat pesannya.
select
  count(*)                                                       as total_users,
  count(*) filter (where is_anonymous)                           as anonymous_users,
  count(*) filter (where not is_anonymous
                     and email is not null
                     and email_confirmed_at is null)             as email_not_confirmed,
  count(*) filter (where deleted_at is not null)                 as soft_deleted
from auth.users;


-- Q21. Provider login yang pernah dipakai (agregat).
select provider, count(*) as identities
from auth.identities
group by provider
order by provider;


-- Q22. Schema yang diekspos Data API, bila diatur lewat konfigurasi role.
--      Hanya pengaturan "pgrst.*"; kosong berarti cek di dashboard
--      (Settings → API → Exposed schemas).
select r.rolname, s as setting
from pg_roles r, unnest(r.rolconfig) as s
where r.rolname = 'authenticator' and s like 'pgrst.%';


-- Q23. Tabel aplikasi yang dipublikasikan untuk Realtime.
select pubname, schemaname, tablename
from pg_publication_tables
where schemaname !~ '^pg_'
  and schemaname not in ('information_schema','auth','storage','realtime','_realtime','supabase_functions','supabase_migrations','extensions','graphql','graphql_public','pgsodium','pgsodium_masks','vault','net','cron','pgbouncer','_analytics','pgtle','topology','tiger','tiger_data')
order by 1, 2, 3;


-- Q24. Role database (tanpa password; pg_roles selalu menyamarkannya).
select rolname, rolsuper, rolcreaterole, rolcanlogin, rolbypassrls
from pg_roles
where rolname !~ '^pg_'
order by rolname;


-- Q25. Fungsi di schema yang DIEKSPOS Data API, termasuk milik extension.
--      (Q12 sengaja mengecualikan fungsi extension dan schema graphql_public.)
--      Ganti daftar schema di baris "in (...)" bila nama schema yang diekspos
--      di dashboard berbeda. from_extension = extension pemilik fungsi.
select
  n.nspname as schema,
  p.proname as name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  pg_get_function_result(p.oid)             as returns,
  (select e.extname from pg_depend d join pg_extension e on e.oid = d.refobjid
    where d.objid = p.oid and d.deptype = 'e' limit 1) as from_extension,
  p.prosecdef                                               as security_definer,
  pg_get_userbyid(p.proowner)                               as owner,
  has_function_privilege('anon', p.oid, 'EXECUTE')          as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public', 'graphql_public')
order by 1, 2;
