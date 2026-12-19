# ADR-0010: Fiscal documents as mutable integration records
- **Status:** Accepted
- **Date:** 2026-12-18

## Context
Each sale and credit note must be reported to the tax authority (eTIMS). The exact specification, including offline behaviour, is not verified yet (Phase 1 checklist) and may change. Meanwhile, ADR-0008 makes sales immutable.

## Options considered
1. **Fiscal columns on `sale`.** Simple, but submission results change over time and would break immutability.
2. **A separate `fiscal_document` per sale and credit note**, holding only integration state.
3. **Separate tables per document type.** Cleaner foreign keys, but duplicated structure.

## Decision
Option 2, with a single table. Exactly one of `sale_id` and `return_id` is set (CHECK), the same pattern as ADR-0006.
- Stable, specification-independent facts are columns: type, status, attempt count, timestamps, reference, QR link, last error.
- Specification-dependent content is kept as the raw JSON response, and a field is promoted to a column only after the specification is verified.
- The document is created in the same transaction as the sale or return, so none can be missed (BR-FIS-02).
- A submission result updates only the fiscal document, never the sale (BR-FIS-03).

## Consequences
- The design survives changes in the tax specification without migrating `sale`.
- The JSON column is a deliberate exception to strict normalization; it holds external data we do not control.
- Background submission and retry logic belongs to the application phase; the database provides the queue (`v_fiscal_backlog`).
