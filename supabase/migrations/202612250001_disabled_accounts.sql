-- A disabled account is refused at the database, not only in the console.
--
-- The policies that already exist check ownership: a row belongs to auth.uid().
-- None of them asks whether that account is still allowed to work, so a session
-- opened before the console disabled it keeps reading and writing everything.
-- These are restrictive policies: PostgreSQL ANDs them with every existing
-- permissive policy instead of replacing one, so ownership rules are unchanged.

create or replace function public.account_is_active()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select p.disabled = false from public.profiles p where p.id = auth.uid()),
    true);
$$;

comment on function public.account_is_active() is
  'False when the caller''s own profile is disabled. Restrictive RLS policies use it so a disabled session can neither read nor write.';

revoke all on function public.account_is_active() from public;
grant execute on function public.account_is_active() to authenticated;

do $$
declare
  t text;
  list text[] := array['accounts','categories','bills','bill_periods','entries','budgets','goals'];
begin
  foreach t in array list loop
    execute format('drop policy if exists account_active_only on public.%I', t);
    execute format(
      'create policy account_active_only on public.%I as restrictive for all to authenticated '
      'using (public.account_is_active()) with check (public.account_is_active())',
      t);
  end loop;
end $$;

-- profiles: the caller keeps the right to read their own row, because the app
-- has to see the flag to tell them why it refused them. Writes are blocked.
drop policy if exists account_active_only_insert on public.profiles;
drop policy if exists account_active_only_update on public.profiles;
drop policy if exists account_active_only_delete on public.profiles;

create policy account_active_only_insert on public.profiles
  as restrictive for insert to authenticated
  with check (public.account_is_active());

create policy account_active_only_update on public.profiles
  as restrictive for update to authenticated
  using (public.account_is_active())
  with check (public.account_is_active());

create policy account_active_only_delete on public.profiles
  as restrictive for delete to authenticated
  using (public.account_is_active());

-- Sign-in itself, not only the session: when the console flips the flag, the
-- account is banned in Auth as well, so no new token is issued. Enabling lifts
-- the ban. This runs in the database, so the panel needs no service key and no
-- extra call: flipping the switch is the whole action.
create or replace function public.sync_auth_ban()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if new.disabled is distinct from old.disabled then
    update auth.users
       set banned_until = case when new.disabled then now() + interval '100 years' else null end
     where id = new.id;
  end if;
  return new;
end;
$$;

comment on function public.sync_auth_ban() is
  'Keeps auth.users.banned_until in step with profiles.disabled, so a disabled account cannot sign in at all.';

drop trigger if exists profiles_sync_auth_ban on public.profiles;
create trigger profiles_sync_auth_ban
  after update of disabled on public.profiles
  for each row execute function public.sync_auth_ban();

-- Accounts already disabled when this runs are banned now, once.
update auth.users u
   set banned_until = now() + interval '100 years'
  from public.profiles p
 where p.id = u.id
   and p.disabled = true
   and u.banned_until is null;

update auth.users u
   set banned_until = null
  from public.profiles p
 where p.id = u.id
   and p.disabled = false
   and u.banned_until is not null;
