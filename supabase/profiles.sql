-- Create a profile for every new Supabase Auth user and backfill existing users.
-- Assumes public.profiles has an id column referencing auth.users(id) and a
-- name column. Any other required columns must have defaults or be added below.

begin;

create or replace function public.nots_handle_new_user_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name)
  values (
    new.id,
    coalesce(
      nullif(btrim(new.raw_user_meta_data ->> 'name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Mahasiswa'
    )
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists nots_create_profile_after_signup on auth.users;
create trigger nots_create_profile_after_signup
  after insert on auth.users
  for each row execute function public.nots_handle_new_user_profile();

insert into public.profiles (id, name)
select
  u.id,
  coalesce(
    nullif(btrim(u.raw_user_meta_data ->> 'name'), ''),
    nullif(split_part(coalesce(u.email, ''), '@', 1), ''),
    'Mahasiswa'
  )
from auth.users u
on conflict (id) do nothing;

commit;
