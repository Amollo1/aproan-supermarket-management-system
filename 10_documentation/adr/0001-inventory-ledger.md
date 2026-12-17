# ADR-0001: Inventory as an append-only ledger with maintained balances
- **Status:** Accepted
- **Date:** 2026-12-17

## Context
Stock changes come from many events: receipts, sales, returns, transfers, adjustments. We need an accurate current balance, a full audit trail, and the ability to explain any discrepancy.

## Options considered
1. **Balance only** (one quantity column updated in place). Fast and simple, but no history; errors cannot be traced.
2. **Ledger only** (compute balance by summing movements). Perfect history, but slow for point-of-sale checks at scale.
3. **Ledger plus maintained balance** (movements are the source of truth; a balance table is updated in the same transaction). Fast reads and full history, at the cost of keeping two structures consistent.

## Decision
Option 3. `stock_movements` is append-only and authoritative. `stock_balances` (per product, location, batch) is updated inside the same transaction as each movement by stored procedures. A reconciliation query and test verify that balances equal movement sums (BR-INV-03).

Concurrency: balance rows are locked with `SELECT ... FOR UPDATE` when deducting stock, so two terminals cannot both take the last unit. Online sales fail on insufficient stock (BR-INV-04). Offline sales are the documented exception (ADR-0002).

## Consequences
- Two structures can drift if code bypasses procedures; mitigate with permissions (applications call procedures, not tables) and the reconciliation test.
- Corrections require reversing movements, which is more work but preserves audit integrity.
- Movements will be the largest table (~8M rows/year); candidate for monthly partitioning in Phase 8, justified as a demonstration rather than a necessity.
