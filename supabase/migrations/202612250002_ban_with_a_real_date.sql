-- 'infinity' is a legal timestamptz and an illegal GoTrue value: the auth server
-- scans banned_until into a time.Time, and a user banned that way cannot be
-- loaded at all - sign-in answers "Database error querying schema" instead of
-- refusing the account. A real far-future timestamp does the same job and stays
-- readable. Run this after 202612250001_disabled_accounts.sql.
create or replace function public.sync_auth_ban()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if new.disabled is distinct from old.disabled then
    update auth.users
       set banned_until = case
             when new.disabled then now() + interval '100 years'
             else null
           end
     where id = new.id;
  end if;
  return new;
end;
$$;

-- Repair the accounts already banned with infinity.
update auth.users
   set banned_until = now() + interval '100 years'
 where banned_until = 'infinity'::timestamptz;

-- And keep the two sides in step for anything that drifted.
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
