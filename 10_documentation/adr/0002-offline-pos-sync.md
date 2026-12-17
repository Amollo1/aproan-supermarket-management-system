# ADR-0002: Offline-capable POS via idempotent central ingestion
- **Status:** Accepted
- **Date:** 2026-12-17

## Context
Branches outside Nairobi may lose internet. Selling must continue. A central database is the single source of truth. No POS application exists yet, so this ADR defines what the database must support.

## Options considered
1. **Online-only POS.** Simplest, but an outage stops sales. Rejected.
2. **Full PostgreSQL replica per branch** with bidirectional replication. Powerful but introduces conflict resolution, operational burden and failure modes disproportionate to the need.
3. **Local store per terminal (e.g. SQLite) with queued sales synced to central PostgreSQL.** Sales are immutable events, so there is little to conflict.

## Decision
Option 3. Database support:
1. `client_uuid` UNIQUE on sales is the idempotency key; internal keys remain BIGINT identity.
2. `occurred_at` (terminal) and `received_at` (server) are stored separately.
3. Terminals have identity and per-terminal receipt number ranges to prevent collisions.
4. Each sale records the price list version used by the terminal.
5. **Conflict policy:** a completed sale is always accepted because goods have left the shop. If stock becomes negative, the sale stands and a row is written to `inventory_exceptions` for reconciliation.
6. `sync_batches` logs every sync attempt and result.

A Python simulator in `09_application/` will queue sales and sync them to test duplicates, retries and out-of-order arrival.

## Consequences
- Terminals may sell at slightly stale prices; accepted and traceable through the price list version.
- Reference data (price snapshot) distribution to terminals is a separate concern, documented but not built.
- eTIMS offline invoicing rules must be verified against current KRA documentation before the fiscal model is finalised.
