-- The picture's bytes, on the account rather than on the phone.
--
-- A picture is too big to live in a row, so the bytes go to Storage and the
-- row keeps the path. The bucket is private: nothing is readable by URL, and
-- every file sits under the user's own id, which is what the policies check.
--
-- Path shape: avatars/<user_id>/avatar.jpg - one picture per account, replaced
-- in place. Nothing here is public, so a path copied out of the app opens
-- nothing for anyone else.
--
-- Idempotent: running it twice changes nothing.

begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- One account's own folder, and nothing else.
drop policy if exists "avatars read own" on storage.objects;
create policy "avatars read own" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "avatars write own" on storage.objects;
create policy "avatars write own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "avatars change own" on storage.objects;
create policy "avatars change own" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "avatars remove own" on storage.objects;
create policy "avatars remove own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

commit;
