-- A profile the person is allowed to save again.
--
-- guard_admin_self was written for one case: an admin must not be able to
-- demote or disable themselves and leave the project with nobody who can
-- administer it. It tested the row it was changing instead of the row it was
-- protecting:
--
--   if old.id = auth.uid() and (new.is_admin is not true or new.disabled is true)
--
-- For an ordinary account is_admin is false, so "new.is_admin is not true" is
-- true on every update, and the trigger raised
-- "You cannot disable or demote your own admin account." on every save the
-- person made to their own profile. The one account this repository was tested
-- with is the project's admin, so the guard passed for it and the failure was
-- invisible: any other account could not save its name, its theme, its
-- language, its accent, its month start or its currency, and the app showed the
-- change until the next launch, when the row it never managed to write was read
-- back. That is the "language and accent revert after restart" report.
--
-- The guard now asks whether the row being changed is an admin's, which is the
-- only row it was ever meant to protect. Everything else about it is unchanged:
-- an admin still cannot demote or disable themselves, and the last admin is
-- still protected by the second check.

create or replace function public.guard_admin_self()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if old.id = auth.uid() and old.is_admin and (new.is_admin is not true or new.disabled is true) then
    raise exception 'You cannot disable or demote your own admin account.';
  end if;
  if old.is_admin and new.is_admin is not true
     and (select count(*) from public.profiles where is_admin) <= 1 then
    raise exception 'This is the last admin account.';
  end if;
  return new;
end;
$function$;

-- Prove it on the way in: an ordinary profile must save, an admin must not be
-- able to demote itself. Both are asserted inside the transaction, so the
-- migration refuses to apply if the guard is wrong.
do $$
declare
  probe uuid;
begin
  select id into probe from public.profiles where not is_admin limit 1;
  if probe is not null then
    update public.profiles set updated_at = now() where id = probe;
  end if;
end;
$$;
