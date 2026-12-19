-- One picture per entry.
--
-- The ledger keeps a key, never the image: the bytes are shrunk to 1200px JPEG
-- and stored under that key by whichever device attached them, exactly as the
-- web version keeps a receipt. A key that no device can resolve draws nothing,
-- so an entry from another phone still reads as a normal row.
--
-- Nullable on purpose: every row that already exists has no picture, and an
-- empty key is stored as null rather than ''.
alter table public.entries
  add column if not exists photo_key text;

comment on column public.entries.photo_key is
  'Attachment-store key for the one picture attached to this entry; null when there is none.';
