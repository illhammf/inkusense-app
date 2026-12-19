-- InkuSense v1 · 09 · backfill profiles (V-11)
--
-- Akun yang dibuat sebelum trigger handle_new_user ada tidak punya baris
-- profiles. Tamu (is_anonymous) dilewati. Aman dijalankan ulang.

insert into public.profiles (id, full_name)
select
  u.id,
  left(
    nullif(btrim(coalesce(u.raw_user_meta_data ->> 'full_name',
                          u.raw_user_meta_data ->> 'name')), ''),
    120)
from auth.users u
where coalesce(u.is_anonymous, false) = false
on conflict (id) do nothing;
