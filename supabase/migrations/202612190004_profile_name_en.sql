-- The account's second name, as a column on its own profile row.
--
-- The app has kept two names since the profile page existed: the one he types
-- and the one for the other language. `profiles` carries display_name only, so
-- a phone that signed in anywhere else came back with one name and lost the
-- other, and the row could not say which language either one was in.
--
-- Additive and idempotent: nothing existing is rewritten, and a project that
-- already has the column is left exactly as it is. The app writes this column
-- only when the row it read actually has it, so a build that ships before this
-- runs keeps the English name on the phone and loses nothing.

alter table public.profiles
  add column if not exists name_en text;
