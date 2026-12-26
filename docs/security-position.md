# What this app defends against, and what it does not

A position, written down on 25 December 2026 so it is a decision on record
rather than a hole someone finds later.

## The threat model for the public beta

Four things, and all four are closed:

1. **Cross-tenant access.** Every table is behind row level security keyed to
   `auth.uid()`, and the anon key is denied on all of them. Proved by reading
   another account's rows with a signed-in session: nothing came back.
2. **Privilege escalation.** A profile cannot raise its own `is_admin`, and it
   cannot change its own privileges at all; the guard runs on insert and on
   update, and the older `guard_admin_self` sits in front of it and refuses
   self-demotion and removing the last admin. Make admin and Remove admin still
   work, proved by driving both through a real admin session and reading the row
   back from the database.
3. **Disabled accounts.** A disabled account is refused by the database itself,
   not only by the app: the row level policies exclude it and a trigger bans it.
   The app also drops the session and says the account was disabled.
4. **Data integrity.** The balance and overdraft rules run on the server rather
   than being trusted from the client, and the migration applied on 25 December
   adds the two checks that stop a wrong number being written at all: an amount
   cannot be negative, and a credit limit cannot be negative or absurd. Both
   were added NOT VALID and then validated in the same transaction, and the
   migration refuses to run at all if an existing row would break it.

## What it does not defend against, and why

**A user editing their own row.** If someone raises the `credit_limit` on their
own account, or changes their own opening balance, the server has no way to tell
that apart from a legitimate edit made through the app. Both values are the
user's own numbers about their own card. A constraint that refused a raised
credit limit would also refuse him the day his bank raises the limit, which is
the ordinary case.

So the balance and overdraft rules are **data-quality guards, not security
boundaries**. They stop a wrong number from being written by accident or by a
bad script. They do not stop a determined person from writing a wrong number on
their own account, because the only thing that could stop that is refusing the
person their own data.

## Where the line sits

The server owns identity, ownership, and the account's own state. It does not
police the values a user sets on their own rows beyond sanity checks, and it
never will while the person who owns the row is the person editing it.

This is the position for the beta. If Moneyday later holds money rather than a
record of money, the line moves, and it moves by adding a server-side source of
truth for the numbers (a bank feed, an imported statement), not by tightening
constraints on values the user types.
