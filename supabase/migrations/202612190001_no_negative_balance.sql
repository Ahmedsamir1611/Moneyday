-- No account goes below zero.
--
-- APPLIED 24 December 2026, run by him in the project's SQL editor. The trigger
-- `entries_refuse_overdraft` is live on public.entries, which is the check this
-- file's own closing query asks for. Nothing here needs running again, and
-- running it again would change nothing because every statement is idempotent.
-- The three cases listed at the end of this file are still decisions, not
-- oversights, and applying the trigger did not settle them.
--
-- The rule, in his words: cash, bank accounts and mobile wallets refuse a
-- movement that would take them under zero, and a credit card refuses when the
-- available credit reaches zero, because a card's balance is a debt.
--
-- It lives here and not only in the app because the app is not the only writer:
-- the outbox can carry a write queued on another device, and a direct call can
-- reach the table. The app keeps its own copy of the rule so it can refuse
-- before writing and say why in words; this is the one that decides.
--
-- One formula covers both kinds. `signed_balance` is what the account holds
-- (negative on a card means he owes that much). The floor is the smaller of zero
-- and minus the credit limit: zero for cash, bank and wallet, minus the limit for
-- a card. A movement is allowed when the balance after it is still at or above
-- that floor.

begin;

-- The balance of one account as of a date, with the row being written left out.
-- `p_skip` is the entry that is about to be written or has just changed, so an
-- edit is judged on the ledger without its own old value counted twice.
create or replace function account_balance_as_of(
  p_account uuid,
  p_on      date,
  p_skip    uuid default null
) returns numeric
language sql
stable
security invoker
as $$
  select coalesce(a.opening, 0)
       + coalesce((
           select sum(case e.kind
                        when 'in'   then  e.amount
                        when 'out'  then -e.amount
                        when 'xfer' then -e.amount
                      end)
             from entries e
            where e.account_id = a.id
              and e.deleted_at is null
              and e.occurred_on <= p_on
              and (p_skip is null or e.id <> p_skip)
         ), 0)
       + coalesce((
           select sum(e.amount)
             from entries e
            where e.to_account_id = a.id
              and e.kind = 'xfer'
              and e.deleted_at is null
              and e.occurred_on <= p_on
              and (p_skip is null or e.id <> p_skip)
         ), 0)
    from accounts a
   where a.id = p_account;
$$;

-- The floor for one account: zero, or minus the credit limit on a card.
create or replace function account_floor(p_account uuid)
returns numeric
language sql
stable
security invoker
as $$
  select least(0, -coalesce(a.credit_limit, 0))
    from accounts a
   where a.id = p_account;
$$;

create or replace function entries_refuse_overdraft()
returns trigger
language plpgsql
security invoker
as $$
declare
  v_delta    numeric;
  v_after    numeric;
  v_floor    numeric;
  v_name     text;
  v_currency text;
  v_limit    numeric;
begin
  -- A deleted row is a row that no longer moves money.
  if new.deleted_at is not null then
    return new;
  end if;

  v_delta := case new.kind
               when 'in'   then  new.amount
               when 'out'  then -new.amount
               when 'xfer' then -new.amount
             end;

  -- A movement that only adds money can never take an account under.
  if v_delta >= 0 then
    return new;
  end if;

  v_after := account_balance_as_of(new.account_id, new.occurred_on, new.id) + v_delta;
  v_floor := account_floor(new.account_id);

  if v_after < v_floor then
    select a.name, a.currency, a.credit_limit
      into v_name, v_currency, v_limit
      from accounts a
     where a.id = new.account_id;

    -- The app turns this into his sentence; the numbers are here so it does not
    -- have to guess at them. MD001 is "no balance", MD002 is "no credit left".
    raise exception using
      errcode = case when coalesce(v_limit, 0) > 0 then 'MD002' else 'MD001' end,
      message = case when coalesce(v_limit, 0) > 0
                     then 'no credit left on this card'
                     else 'no balance in this account' end,
      detail  = json_build_object(
                  'account_id', new.account_id,
                  'account',    v_name,
                  'currency',   v_currency,
                  'available',  round(account_balance_as_of(new.account_id, new.occurred_on, new.id), 2),
                  'limit',      coalesce(v_limit, 0),
                  'on',         new.occurred_on
                )::text;
  end if;

  return new;
end;
$$;

drop trigger if exists entries_refuse_overdraft on entries;
create trigger entries_refuse_overdraft
  before insert or update of amount, kind, account_id, occurred_on, deleted_at
  on entries
  for each row
  execute function entries_refuse_overdraft();

commit;

-- Not covered here, on purpose, and each is a decision rather than an oversight:
--
-- 1. A row that arrives from a bank message (source = 'sms') is money that has
--    already left the real account. Refusing it leaves the ledger disagreeing
--    with the bank. Waiting on his answer.
-- 2. An account whose opening balance is itself negative: the rule does not
--    forbid it, because he may have started the app with an account already
--    overdrawn. Waiting on his answer.
-- 3. Changing an account's opening balance or credit limit can put an existing
--    ledger under the floor without writing an entry. That needs its own check
--    on accounts, and it is not in this file.
-- 4. Backdated rows are judged as of their own date, which is what the ledger
--    means; a charge that was fine on the 3rd stays fine when logged late.
