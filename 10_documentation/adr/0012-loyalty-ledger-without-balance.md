# ADR-0012: Loyalty points as a ledger with a derived balance
- **Status:** Accepted
- **Date:** 2026-12-19
- **Compare with:** ADR-0001

## Context
Loyalty points are earned, spent and reversed. We need a trustworthy balance and a full explanation of how it was reached. ADR-0001 chose a stored balance for stock.

## Options considered
1. **Stored balance on the customer.** Fast to read, but it can drift and hides history.
2. **Ledger plus a maintained balance table**, as for stock.
3. **Ledger only**, with the balance as the sum of the customer's rows.

## Decision
Option 3. Stock needs a stored balance because the same product row is read on almost every sale and the movement table holds millions of rows. A customer has a few hundred ledger rows at most, and only one customer is read at a time, so a sum over an indexed `customer_id` is fast.
- No second structure to keep consistent; the balance is correct by construction (BR-CUS-02).
- Concurrency is handled by locking the customer row while a redemption checks the balance and inserts its rows (BR-CUS-08).
- Each earning row records the rule used and the spend it was based on, so rate changes never rewrite history.
- If measurement in Phase 8 ever shows a problem, a maintained balance can be added the way `stock_balance` was, with a reconciliation view.

## Consequences
- Simplest correct design for the volume assumed (about 270,000 ledger rows a year).
- A reversal after points were spent can leave a negative balance; redemption is blocked until it recovers (BR-CUS-10).
- Points expiry is out of scope; it would need per-earn tracking and is a v2 topic.
