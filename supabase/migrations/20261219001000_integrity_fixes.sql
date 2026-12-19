-- InkuSense v1 · 10 · perbaikan integritas setelah review (Tahap 03C-1b)
--
-- Migration 01–09 tidak diedit karena sudah diterapkan di project uji.
-- Uji: supabase/verification/rls_scenarios.sql T-11, T-12, T-13;
-- post_migration_checks.sql C00 ("kolom stempel server dapat diisi klien").

-- 1. Stempel status jadwal hanya saat INSERT dan saat status diubah.
--    Sebelumnya trigger berjalan pada setiap UPDATE, termasuk UPDATE dari
--    FK ON DELETE SET NULL saat akun pencatat dihapus, sehingga recorded_at
--    berganti menjadi waktu penghapusan.
drop trigger schedule_completions_stamp on public.schedule_completions;

create trigger schedule_completions_stamp
  before insert or update of status on public.schedule_completions
  for each row execute function private.stamp_schedule_completion();

-- 2. created_at riwayat diisi server. INSERT tingkat tabel diganti INSERT per
--    kolom tanpa created_at. id (kirim ulang yang aman), child_id, recorded_by
--    (tetap dicek policy = auth.uid()), dan occurred_at (data offline) tetap
--    boleh dikirim klien.
revoke insert on table public.communication_events from authenticated;
grant insert (id, child_id, recorded_by, kind, text_content, sign_mode, occurred_at)
  on table public.communication_events to authenticated;

revoke insert on table public.quiz_attempts from authenticated;
grant insert (id, child_id, recorded_by, score, total_questions, occurred_at)
  on table public.quiz_attempts to authenticated;

-- 3. Skor kuis harus punya minimal satu soal.
alter table public.quiz_attempts
  drop constraint quiz_attempts_total_questions_check,
  add constraint quiz_attempts_total_questions_check check (total_questions > 0);
