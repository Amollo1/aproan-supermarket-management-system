# ADR-0008: Sales are immutable events with snapshot values
- **Status:** Accepted
- **Date:** 2026-12-18

## Context
Sales are the core financial record. They must be reproducible years later, safe against tampering, and compatible with offline terminals that deliver sales late and possibly more than once.

## Options considered
1. **Mutable sale with a status column.** Familiar, but changing posted rows destroys history and needs heavy audit triggers.
2. **Immutable sale; later events are separate records.** Voids and returns reference the sale; fiscal submission is a separate status record; the sale itself never changes.

## Decision
Option 2.
- `sale`, `sale_item` and `payment` rows are never updated or deleted (BR-SAL-05). Database permissions deny UPDATE and DELETE to application roles, and a trigger blocks them for everyone else except migrations.
- Price, tax class, tax rate, tax amount and cost of goods are **copied onto the line** at posting time (BR-SAL-02, BR-SAL-24).
- `client_uuid` makes ingestion idempotent; `occurred_at` and `received_at` separate terminal time from server time (ADR-0002).
- A sale's shift, terminal and location are kept consistent by composite foreign keys, so Row-Level Security can filter on `location_id` without a join and the database rejects contradictions.
- Rounding happens once per line, in one function, and the rounded values are stored. Header totals are stored too and verified by a reconciliation test.

## Consequences
- "Is this sale voided or returned?" is answered by looking for a return record, not a flag. Views hide this from reports.
- The early idea of a `COMPLETED / VOIDED / RETURNED` column is dropped. If online orders arrive in v2, they get their own order document before becoming a sale.
- Reports are more reliable because the numbers were fixed at the moment of sale.
- Offline sales receive their cost at posting time rather than sale time, a documented limitation.
