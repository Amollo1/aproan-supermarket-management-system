# ADR-0009: Offline sync ingestion processes items independently
- **Status:** Accepted
- **Date:** 2026-12-18
- **Builds on:** ADR-0002

## Context
A terminal that was offline sends a batch of queued shifts, sales and returns. Some items may already exist (a retry), some may be invalid, and a few may be suspicious (wrong clock, stale prices). A real sale must never be lost, and one bad item must not block the rest.

## Options considered
1. **One transaction per batch.** Simple, but a single bad item rolls back everything and the terminal retries forever.
2. **One transaction per item with a per-item result log.** More logic, but failures are isolated and visible.

## Decision
Option 2.
- Items are processed in the order shifts, sales, returns, each in its own transaction (BR-OFF-06).
- Every received item gets a `sync_batch_item` row with an outcome: ACCEPTED, DUPLICATE (the `client_uuid` already exists; nothing new is stored) or REJECTED.
- REJECTED items keep their raw payload and a reason code, so support can correct and replay them (BR-OFF-07). Rejection is reserved for items that cannot be stored at all, for example an unknown product.
- Suspicious but valid items are **accepted and flagged**, not rejected: stale price (`price_mismatch`), odd timestamp (`clock_suspect`), reopened shift (`shift_reopened`). The goods have physically left, so the record must exist (ADR-0002).
- Batch-level counts are derived from the items, never stored, so they cannot disagree with the log.

## Consequences
- The terminal can safely re-send a batch at any time.
- Support and managers get a queryable list of problems (`v_sync_rejections`, `v_price_mismatches`).
- More states to test in Phase 7: duplicates, out-of-order arrival, partial failure, replayed rejections.
