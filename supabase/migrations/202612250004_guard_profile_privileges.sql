-- A signed-in user could make themselves an admin, two ways.
--
-- 1. UPDATE. The policy on profiles ties a write to ownership, not to columns,
--    so PATCH profiles {is_admin: true} on your own row returned 200 and one
--    row. The same hole would let a user clear their own disabled flag.
-- 2. INSERT. A user whose profile row is missing - a brand-new signup before
--    the row is created, or a row deleted by an admin - can insert it with
--    is_admin true. Proved: a fresh account with its row removed, signed in
--    normally, POSTed its own row with is_admin true and got 201.
--
-- DELETE is already closed at the grant level ("permission denied for table
-- profiles" for a normal user), and inserting a row for someone else's id is
-- refused by the policy ("new row violates row-level security policy"), so
-- those two need nothing.
--
-- A trigger now guards both insert and update. It runs before the row is
-- written, so no policy is replaced and the ownership rules stay as they are.

create or replace function public.guard_profile_privileges()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  caller_is_admin boolean;
begin
  -- No caller means the service role or the SQL editor: trusted, nothing to check.
  if auth.uid() is null then
    return new;
  end if;

  select exists (
    select 1 from public.profiles p
     where p.id = auth.uid() and p.is_admin and not p.disabled
  ) into caller_is_admin;

  if tg_op = 'INSERT' then
    -- A user may only create their own row, and only without powers.
    if new.id is distinct from auth.uid() then
      raise exception 'a profile row can only be created for yourself' using errcode = '42501';
    end if;
    if not caller_is_admin and (new.is_admin is true or new.disabled is true) then
      raise exception 'only an admin can create a profile with is_admin or disabled set' using errcode = '42501';
    end if;
    return new;
  end if;

  if new.id is distinct from old.id then
    raise exception 'a profile id cannot be changed' using errcode = '42501';
  end if;

  if new.is_admin is distinct from old.is_admin or new.disabled is distinct from old.disabled then
    if not caller_is_admin then
      raise exception 'only an admin can change is_admin or disabled' using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

comment on function public.guard_profile_privileges() is
  'Refuses is_admin and disabled on insert, and any change to them on update, unless the caller is an active admin. Also refuses a profile row for anyone but yourself on insert, and any change to a profile id.';

drop trigger if exists profiles_guard_privileges on public.profiles;
create trigger profiles_guard_privileges
  before insert or update on public.profiles
  for each row execute function public.guard_profile_privileges();
