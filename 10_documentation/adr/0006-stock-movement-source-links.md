# ADR-0006: Stock movements reference their source line through nullable foreign keys
- **Status:** Accepted
- **Date:** 2026-12-17

## Context
A stock movement is caused by a line on a receipt, sale, return, transfer or adjustment. We need to trace any movement to its cause and prevent orphans.

## Options considered
1. **Polymorphic reference** (`reference_type`, `reference_id`). One pair of columns, flexible, but the database cannot enforce that the referenced row exists.
2. **Nullable FK per source type** with a CHECK that exactly one is set. Real referential integrity; a wider table.
3. **Supertype table** (`stock_document_line`) that every source line also inserts into. Clean FK, but every document table needs an extra link and extra writes.

## Decision
Option 2. `stock_movement` has five nullable FKs (`goods_receipt_item_id`, `sale_item_id`, `sale_return_item_id`, `transfer_item_id`, `adjustment_item_id`), plus `reverses_movement_id` for corrections. A CHECK requires exactly one source unless the type is REVERSAL, and a second CHECK ties each movement type to its allowed source column (BR-INV-14, BR-INV-15).

## Consequences
- Orphan movements are impossible; traceability queries are plain joins.
- Null columns cost little in PostgreSQL (a null bitmap), even at ~8M rows a year.
- Adding a new source type later (for example, supplier returns) needs a new column and a migration. Acceptable and explicit.
- Migration order matters: the source tables must exist before the foreign keys are added (handled in Phase 4).
