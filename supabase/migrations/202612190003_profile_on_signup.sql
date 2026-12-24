-- Every account needs its profiles row before it can write anything.
--
-- APPLIED 24 December 2026, run by him in the project's SQL editor. The result
-- came back as this file's own check asks: no account without a profile row,
-- and the trigger on auth.users in place. Nothing here needs running again, and
-- running it again would change nothing because every statement is idempotent.
--
-- Every data table carries a foreign key to public.profiles (accounts, bills,
-- categories, entries, goals, budgets, and bill_periods through its bill), and
-- profiles.id is a foreign key to auth.users. The app never inserts a profile
-- row and profiles has no INSERT policy, so the row has to be made by the
-- database when the user is made. Without it the first write of any kind is
-- refused with 23503 and, until 0.1.95, that refusal was never shown: a 500 EGP
-- account sat on the phone saying it had not reached the server.
--
-- Two parts: the trigger that makes the row for every new user, and a backfill
-- for the users that already exist, so an account created before this file ran
-- is repaired without making a new one.

begin;

-- One row per user, made as the owner of the function, so no INSERT policy on
-- profiles is needed and the row cannot be blocked by row-level security.
create or replace function public.moneyday_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id)
  values (new.id)
  on conflict (id) do nothing;
  return new;
end;
$$;

comment on function public.moneyday_profile_for_new_user() is
  'Makes the profiles row every data table points at, when the user is created.';

drop trigger if exists moneyday_profile_for_new_user on auth.users;
create trigger moneyday_profile_for_new_user
  after insert on auth.users
  for each row
  execute function public.moneyday_profile_for_new_user();

-- The users that already exist: the account signed in now among them.
insert into public.profiles (id)
select u.id
from auth.users u
where not exists (
  select 1 from public.profiles p where p.id = u.id
)
on conflict (id) do nothing;

commit;
