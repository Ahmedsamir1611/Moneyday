-- Deleting a user, done in the database so the client never holds a service key.
--
-- The console calls this as the signed-in admin. The function checks that the
-- caller is an active admin, refuses to delete the caller, refuses to remove the
-- last admin, then deletes the account's own rows and the auth user with it.
-- Rows are deleted explicitly rather than relying on cascade rules, so this does
-- not depend on how the foreign keys were created.
--
-- The parameter is target_user, not target: public.budgets has a column called
-- target, and an unqualified reference to a parameter with that name is
-- ambiguous to PL/pgSQL, which refuses the whole function.

create or replace function public.admin_delete_user(target_user uuid)
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  active_admins int;
begin
  if not exists (
    select 1 from public.profiles
     where id = auth.uid() and is_admin and not disabled
  ) then
    raise exception 'only an active admin can delete a user' using errcode = '42501';
  end if;

  if target_user = auth.uid() then
    raise exception 'an admin cannot delete their own account' using errcode = '42501';
  end if;

  if exists (select 1 from public.profiles where id = target_user and is_admin) then
    select count(*) into active_admins
      from public.profiles
     where is_admin and not disabled and id <> target_user;
    if active_admins = 0 then
      raise exception 'that is the last admin; make another admin first' using errcode = '42501';
    end if;
  end if;

  -- The account's own data, children before parents: bill periods point at both
  -- bills and entries, entries point at bills, categories and accounts, and
  -- budgets point at categories.
  delete from public.bill_periods where user_id = target_user;
  delete from public.entries      where user_id = target_user;
  delete from public.budgets      where user_id = target_user;
  delete from public.goals        where user_id = target_user;
  delete from public.bills        where user_id = target_user;
  delete from public.categories   where user_id = target_user;
  delete from public.accounts     where user_id = target_user;

  -- The profile, then the auth user itself, so the address cannot be signed in
  -- with again. Everything else that referenced the profile is gone above.
  delete from public.profiles where id = target_user;
  delete from auth.users where id = target_user;
end;
$$;

comment on function public.admin_delete_user(uuid) is
  'Permanently deletes a user and everything they own. Admin only, refuses self and the last admin.';

revoke all on function public.admin_delete_user(uuid) from public;
grant execute on function public.admin_delete_user(uuid) to authenticated;
