-- Installments: a plan he types three numbers for, and one row per payment.
--
-- A plan is the total, how many payments, and the month the first one falls in;
-- the app works out each payment and its date. A payment is a row because a
-- payment is a thing that happened: it can be paid, it can point at the
-- transaction that paid it, and it can be corrected without touching the plan.
--
-- Nothing here touches an existing row. Every column on an existing table is
-- left exactly as it is; these are two new tables and their rules.

create table if not exists public.installments (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  legacy_id text null,
  name text not null,
  -- The whole thing, not one payment.
  total numeric not null check (total > 0),
  -- A plan is at least two payments; one payment is a purchase.
  payments smallint not null check (payments between 2 and 120),
  -- The period the first payment falls due in, `yyyy-MM`.
  first_period text not null check (first_period ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  due_day smallint not null default 1 check (due_day between 1 and 31),
  account_id uuid null,
  category_id uuid null,
  paused boolean not null default false,
  rev bigint not null default 1,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  deleted_at timestamp with time zone null,
  constraint installments_pkey primary key (id),
  constraint installments_user_id_id_key unique (user_id, id),
  constraint installments_profile_fkey foreign key (user_id) references public.profiles(id) on delete cascade,
  constraint installments_account_fkey foreign key (user_id, account_id)
    references public.accounts(user_id, id) on delete set null,
  constraint installments_category_fkey foreign key (user_id, category_id)
    references public.categories(user_id, id) on delete set null
);

create table if not exists public.installment_payments (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  installment_id uuid not null,
  -- The period this payment settles, `yyyy-MM`. One payment per period per
  -- plan, which is what makes paying twice the same month the same payment.
  period text not null check (period ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  number smallint not null check (number >= 1),
  amount numeric not null check (amount > 0),
  due_on date not null,
  paid_at timestamp with time zone null,
  -- The transaction that paid it, when there is one: a payment can be the
  -- ledger row itself, and the plan works when it is not.
  entry_id uuid null,
  rev bigint not null default 1,
  updated_at timestamp with time zone not null default now(),
  deleted_at timestamp with time zone null,
  constraint installment_payments_pkey primary key (id),
  constraint installment_payments_period_key unique (user_id, installment_id, period),
  constraint installment_payments_profile_fkey foreign key (user_id) references public.profiles(id) on delete cascade,
  constraint installment_payments_plan_fkey foreign key (user_id, installment_id)
    references public.installments(user_id, id) on delete cascade,
  constraint installment_payments_entry_fkey foreign key (user_id, entry_id)
    references public.entries(user_id, id) on delete set null
);

create index if not exists installments_user_due_idx
  on public.installments (user_id, first_period) where deleted_at is null;
create index if not exists installment_payments_plan_idx
  on public.installment_payments (user_id, installment_id, period) where deleted_at is null;

alter table public.installments enable row level security;
alter table public.installment_payments enable row level security;

drop policy if exists installments_read on public.installments;
create policy installments_read on public.installments
  for select using ((select auth.uid()) = user_id);
drop policy if exists installments_add on public.installments;
create policy installments_add on public.installments
  for insert with check ((select auth.uid()) = user_id);
drop policy if exists installments_change on public.installments;
create policy installments_change on public.installments
  for update using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists installments_delete_own on public.installments;
create policy installments_delete_own on public.installments
  for delete using (auth.uid() = user_id);

drop policy if exists installment_payments_read on public.installment_payments;
create policy installment_payments_read on public.installment_payments
  for select using ((select auth.uid()) = user_id);
drop policy if exists installment_payments_add on public.installment_payments;
create policy installment_payments_add on public.installment_payments
  for insert with check ((select auth.uid()) = user_id);
drop policy if exists installment_payments_change on public.installment_payments;
create policy installment_payments_change on public.installment_payments
  for update using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists installment_payments_delete_own on public.installment_payments;
create policy installment_payments_delete_own on public.installment_payments
  for delete using (auth.uid() = user_id);

grant select, insert, update, delete on public.installments to authenticated;
grant select, insert, update, delete on public.installment_payments to authenticated;
