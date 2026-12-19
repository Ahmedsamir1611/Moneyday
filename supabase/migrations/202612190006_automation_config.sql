-- The SMS automation rules, on the account.
--
-- Banks, the senders that write as them, and which account each one files
-- into, are his settings and not the phone's: an earlier build kept them in one
-- key on the device, so a reinstall lost them and a second phone started from
-- nothing. One jsonb column on the profile row is enough - it is small, it is
-- read and written as one piece, and it needs no table of its own.
--
-- The app reads the old key once on the first launch after this build, writes
-- the rules here, and deletes the key from the phone.

alter table public.profiles
  add column if not exists automation_config jsonb not null default '{}'::jsonb;
