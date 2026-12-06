-- =============================================================================
-- NOTS - Row Level Security (RLS) untuk tabel profiles, courses, tasks, reminders
-- Lokasi di repository: supabase/policies.sql
--
-- Tujuan: tiap pengguna hanya bisa melihat dan mengubah datanya sendiri.
--
-- Cara pakai: Supabase Dashboard > SQL Editor > New query > tempel isi berkas
-- ini > Run. Aman dijalankan ulang, karena:
--   * seluruh isi berjalan dalam satu transaksi (semua berhasil atau tidak
--     sama sekali, tidak ada celah saat RLS aktif tapi policy belum ada);
--   * hanya policy berawalan "nots_" yang dibuat ulang. Policy lain di project
--     tidak dihapus atau diubah.
--
-- Catatan penting:
--   * Policy Postgres bersifat permisif: kalau ada policy lain yang lebih
--     longgar (misalnya using (true)) pada tabel yang sama, policy itu tetap
--     berlaku dan melemahkan aturan di sini. Jalankan kueri audit di bagian
--     bawah untuk memastikan tidak ada yang seperti itu.
--   * Role "anon" (belum login) tidak diberi policy apa pun, jadi ditolak.
--   * Kunci service_role melewati RLS dan tidak boleh dipakai di aplikasi.
-- =============================================================================

begin;

alter table public.profiles  enable row level security;
alter table public.courses   enable row level security;
alter table public.tasks     enable row level security;
alter table public.reminders enable row level security;

-- -----------------------------------------------------------------------------
-- profiles (pemilik: kolom id = id akun di auth.users)
-- Tidak ada policy delete: profil ikut terhapus bersama akunnya, bukan oleh
-- pengguna secara langsung.
-- Policy insert disediakan kalau profil dibuat dari aplikasi. Kalau profil
-- dibuat oleh trigger di auth.users (function security definer), trigger itu
-- tidak terpengaruh RLS.
-- -----------------------------------------------------------------------------
drop policy if exists nots_profiles_select_own on public.profiles;
create policy nots_profiles_select_own on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id);

drop policy if exists nots_profiles_insert_own on public.profiles;
create policy nots_profiles_insert_own on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists nots_profiles_update_own on public.profiles;
create policy nots_profiles_update_own on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- -----------------------------------------------------------------------------
-- courses (pemilik: user_id)
-- -----------------------------------------------------------------------------
drop policy if exists nots_courses_select_own on public.courses;
create policy nots_courses_select_own on public.courses
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists nots_courses_insert_own on public.courses;
create policy nots_courses_insert_own on public.courses
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists nots_courses_update_own on public.courses;
create policy nots_courses_update_own on public.courses
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists nots_courses_delete_own on public.courses;
create policy nots_courses_delete_own on public.courses
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- -----------------------------------------------------------------------------
-- tasks (pemilik: user_id)
-- Saat tambah/ubah, course_id harus kosong atau milik pengguna yang sama.
-- Ini mencegah menautkan tugas ke mata kuliah milik orang lain, yang akan
-- membuat penghapusan mata kuliah itu ditolak foreign key.
-- (Di dalam subquery, course_id merujuk ke kolom tasks.course_id.)
-- -----------------------------------------------------------------------------
drop policy if exists nots_tasks_select_own on public.tasks;
create policy nots_tasks_select_own on public.tasks
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists nots_tasks_insert_own on public.tasks;
create policy nots_tasks_insert_own on public.tasks
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and (
      course_id is null
      or exists (
        select 1 from public.courses c
        where c.id = course_id
          and c.user_id = (select auth.uid())
      )
    )
  );

drop policy if exists nots_tasks_update_own on public.tasks;
create policy nots_tasks_update_own on public.tasks
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and (
      course_id is null
      or exists (
        select 1 from public.courses c
        where c.id = course_id
          and c.user_id = (select auth.uid())
      )
    )
  );

drop policy if exists nots_tasks_delete_own on public.tasks;
create policy nots_tasks_delete_own on public.tasks
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- -----------------------------------------------------------------------------
-- reminders (pemilik: user_id)
-- Saat tambah/ubah, task_id harus tugas milik pengguna yang sama.
-- (Di dalam subquery, task_id merujuk ke kolom reminders.task_id.)
-- -----------------------------------------------------------------------------
drop policy if exists nots_reminders_select_own on public.reminders;
create policy nots_reminders_select_own on public.reminders
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists nots_reminders_insert_own on public.reminders;
create policy nots_reminders_insert_own on public.reminders
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.tasks t
      where t.id = task_id
        and t.user_id = (select auth.uid())
    )
  );

drop policy if exists nots_reminders_update_own on public.reminders;
create policy nots_reminders_update_own on public.reminders
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.tasks t
      where t.id = task_id
        and t.user_id = (select auth.uid())
    )
  );

drop policy if exists nots_reminders_delete_own on public.reminders;
create policy nots_reminders_delete_own on public.reminders
  for delete to authenticated
  using ((select auth.uid()) = user_id);

commit;

-- =============================================================================
-- AUDIT (hanya membaca, tidak mengubah apa pun). Salin dan jalankan terpisah.
-- =============================================================================

-- 1. RLS harus aktif (rowsecurity = true) di keempat tabel.
-- select tablename, rowsecurity
-- from pg_tables
-- where schemaname = 'public'
--   and tablename in ('profiles', 'courses', 'tasks', 'reminders');

-- 2. Daftar semua policy. Cari yang kolom qual / with_check-nya hanya "true",
--    karena policy seperti itu membuka data ke semua pengguna.
-- select tablename, policyname, cmd, roles, qual, with_check
-- from pg_policies
-- where schemaname = 'public'
--   and tablename in ('profiles', 'courses', 'tasks', 'reminders')
-- order by tablename, cmd, policyname;

-- 3. Trigger pembuat profil di auth.users (kalau ada), dan apakah function-nya
--    security definer (prosecdef = true). Kalau false dan RLS profiles aktif,
--    pendaftaran akun baru bisa gagal membuat profil.
-- select t.tgname, p.proname, p.prosecdef
-- from pg_trigger t
-- join pg_proc p on p.oid = t.tgfoid
-- where t.tgrelid = 'auth.users'::regclass and not t.tgisinternal;

-- =============================================================================
-- PENGUJIAN dengan dua akun (jalankan satu per satu; perintah yang gagal
-- membatalkan transaksinya, jadi mulai lagi dari "begin;").
-- Ganti UUID_A dan UUID_B dengan id dua pengguna (Authentication > Users).
-- =============================================================================

-- a. Sebagai A: hanya tugas milik A yang terlihat.
-- begin;
--   set local role authenticated;
--   select set_config('request.jwt.claims', '{"sub":"UUID_A","role":"authenticated"}', true);
--   select user_id, count(*) from public.tasks group by user_id;
-- rollback;

-- b. Sebagai A: menambah tugas atas nama B harus ERROR (kode 42501).
-- begin;
--   set local role authenticated;
--   select set_config('request.jwt.claims', '{"sub":"UUID_A","role":"authenticated"}', true);
--   insert into public.tasks (user_id, title) values ('UUID_B', 'uji RLS');
-- rollback;

-- c. Sebagai A: mengubah tugas milik B harus "UPDATE 0" (tidak ada baris).
-- begin;
--   set local role authenticated;
--   select set_config('request.jwt.claims', '{"sub":"UUID_A","role":"authenticated"}', true);
--   update public.tasks set title = 'diubah A' where user_id = 'UUID_B';
-- rollback;

-- d. Tanpa login (anon): harus 0 baris atau ditolak.
-- begin;
--   set local role anon;
--   select count(*) from public.tasks;
-- rollback;

-- =============================================================================
-- PEMBERSIHAN POLICY LAMA (jalankan SETELAH policies.sql berhasil dan audit
-- no. 2 menunjukkan policy "nots_" sudah ada).
--
-- Policy bersifat permisif (digabung dengan OR). Dua policy insert lama di
-- bawah hanya memeriksa user_id, jadi mereka melewati pemeriksaan tambahan
-- (course_id / task_id harus milik sendiri) di policy nots_ yang lebih ketat.
-- Hapus keduanya supaya aturan ketat benar-benar berlaku:
--
-- drop policy if exists "allow insert own task"     on public.tasks;
-- drop policy if exists "allow insert own reminder" on public.reminders;
--
-- Sisanya hanya duplikat dengan logika yang sama (tidak berbahaya). Hapus
-- hanya yang benar-benar tampil di audit, dan beri tahu pembuat project dulu:
--
-- drop policy if exists "allow select own reminder" on public.reminders;
-- drop policy if exists "allow delete own reminder" on public.reminders;
-- drop policy if exists courses_select_own on public.courses;
-- drop policy if exists courses_insert_own on public.courses;
-- drop policy if exists courses_update_own on public.courses;
-- drop policy if exists courses_delete_own on public.courses;