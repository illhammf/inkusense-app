-- InkuSense · pemeriksaan pasca-migration (READ-ONLY)
--
-- Jalankan setiap query secara terpisah setelah migration diterapkan.
-- Tidak mengubah apa pun dan tidak membaca data pengguna.
-- Query C00 adalah ringkasan pelanggaran: hasil yang benar = 0 baris.

-- C00 · Pelanggaran aturan keamanan (harus 0 baris) ---------------------------
with app_tables as (
  select c.oid, c.relname, c.relrowsecurity, c.relowner, c.relacl
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r', 'p')
),
table_acl as (
  select t.relname,
         case when a.grantee = 0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end as grantee,
         a.privilege_type
  from app_tables t
  cross join lateral aclexplode(coalesce(t.relacl, acldefault('r', t.relowner))) a
),
app_functions as (
  select p.oid, n.nspname, p.proname, p.prosecdef, p.proconfig, p.proowner, p.proacl,
         n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')' as signature
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private')
    and p.proname <> 'rls_auto_enable'  -- bawaan Supabase (event trigger), lihat 01_inspection_results.md
),
function_acl as (
  select f.signature,
         case when a.grantee = 0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end as grantee,
         a.privilege_type
  from app_functions f
  cross join lateral aclexplode(coalesce(f.proacl, acldefault('f', f.proowner))) a
)
select 'tabel tanpa RLS' as masalah, relname as objek, null as detail
from app_tables where not relrowsecurity
union all
select 'tabel tanpa policy', t.relname, null
from app_tables t
where not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = t.relname)
union all
select 'hak tabel untuk PUBLIC/anon', relname, grantee || ': ' || string_agg(privilege_type, ', ')
from table_acl where grantee in ('PUBLIC', 'anon')
group by relname, grantee
union all
select 'hak berbahaya untuk authenticated', relname, string_agg(privilege_type, ', ')
from table_acl
where grantee = 'authenticated'
  and privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN')
group by relname
union all
select 'function dapat dijalankan PUBLIC/anon', signature, grantee
from function_acl where grantee in ('PUBLIC', 'anon') and privilege_type = 'EXECUTE'
union all
select 'SECURITY DEFINER tanpa search_path kosong', signature, array_to_string(proconfig, ', ')
from app_functions
where prosecdef and not coalesce(proconfig @> array['search_path=""'], false)
union all
select 'function tanpa search_path tetap', signature, null
from app_functions
where proconfig is null or not exists (select 1 from unnest(proconfig) c where c like 'search_path=%')
union all
select 'schema private dapat diakses anon/PUBLIC', 'private', null
where has_schema_privilege('anon', 'private', 'USAGE')
   or exists (select 1 from pg_namespace n, aclexplode(n.nspacl) a
              where n.nspname = 'private' and a.grantee = 0)
union all
select 'kolom stempel server dapat diisi klien', k.tbl || '.' || k.col, p.priv
from (values ('communication_events', 'created_at'), ('quiz_attempts', 'created_at'),
             ('schedule_completions', 'recorded_at'), ('schedule_completions', 'recorded_by')) k(tbl, col)
cross join (values ('INSERT'), ('UPDATE')) p(priv)
where has_column_privilege('authenticated', format('public.%I', k.tbl), k.col, p.priv)
union all
select 'sequence dapat dipakai anon/authenticated', c.relname, pg_get_userbyid(a.grantee) || ': ' || a.privilege_type
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join lateral aclexplode(coalesce(c.relacl, acldefault('s', c.relowner))) a
where n.nspname = 'public' and c.relkind = 'S'
  and (a.grantee = 0 or pg_get_userbyid(a.grantee) in ('anon', 'authenticated'));

-- C01 · Tabel, RLS, jumlah policy, pemilik -----------------------------------
select c.relname as tabel,
       c.relrowsecurity as rls_aktif,
       c.relforcerowsecurity as rls_dipaksa,
       pg_get_userbyid(c.relowner) as pemilik,
       (select count(*) from pg_policies p
         where p.schemaname = 'public' and p.tablename = c.relname) as jumlah_policy
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
order by 1;

-- C02 · Hak tingkat tabel untuk anon / authenticated / PUBLIC -----------------
select c.relname as tabel,
       case when a.grantee = 0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end as penerima,
       string_agg(a.privilege_type, ', ' order by a.privilege_type) as hak
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
where n.nspname = 'public' and c.relkind in ('r', 'p')
  and (a.grantee = 0 or pg_get_userbyid(a.grantee) in ('anon', 'authenticated'))
group by 1, 2
order by 1, 2;

-- C03 · Hak tingkat kolom (grant per kolom) -----------------------------------
select c.relname as tabel,
       pg_get_userbyid(x.grantee) as penerima,
       x.privilege_type as hak,
       string_agg(a.attname, ', ' order by a.attnum) as kolom
from pg_attribute a
join pg_class c on c.oid = a.attrelid
join pg_namespace n on n.oid = c.relnamespace
cross join lateral aclexplode(a.attacl) x
where n.nspname = 'public' and a.attnum > 0 and not a.attisdropped and a.attacl is not null
group by 1, 2, 3
order by 1, 2, 3;

-- C04 · Function di public dan private ----------------------------------------
select n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')' as fungsi,
       p.prosecdef as security_definer,
       array_to_string(p.proconfig, ', ') as pengaturan,
       pg_get_userbyid(p.proowner) as pemilik,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
               where a.grantee = 0 and a.privilege_type = 'EXECUTE') as public_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public', 'private')
order by 1;

-- C05 · Policy ---------------------------------------------------------------
select tablename as tabel, policyname as policy, permissive, roles, cmd
from pg_policies
where schemaname = 'public'
order by 1, 2;

-- C06 · Trigger di auth.users dan tabel public --------------------------------
select t.tgrelid::regclass as tabel, t.tgname as trigger, pg_get_triggerdef(t.oid) as definisi
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where not t.tgisinternal
  and (n.nspname = 'public' or (n.nspname = 'auth' and c.relname = 'users'))
order by 1, 2;

-- C07 · Hak schema --------------------------------------------------------------
select n.nspname as schema,
       has_schema_privilege('anon', n.oid, 'USAGE') as anon_usage,
       has_schema_privilege('authenticated', n.oid, 'USAGE') as authenticated_usage,
       has_schema_privilege('authenticated', n.oid, 'CREATE') as authenticated_create
from pg_namespace n
where n.nspname in ('public', 'private')
order by 1;

-- C08 · Sisa akun uji (harus 0 setelah rls_scenarios.sql) ---------------------
select count(*) as akun_uji_tersisa
from auth.users
where email like '%@rls-test.invalid';
