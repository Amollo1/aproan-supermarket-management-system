# ADR-0007: Procurement documents, derived quantities and header-level matching
- **Status:** Accepted
- **Date:** 2026-12-18

## Context
Procurement creates a chain of documents: purchase order, goods receipt, supplier invoice. We must show differences between what was ordered, delivered and billed, keep posted documents unchangeable, and avoid stored values that drift.

## Decisions
1. **Received quantity is derived, not stored.** It is the sum of accepted quantities on POSTED GRN lines per PO line. A stored counter would need updating on every receipt, reversal and correction and could disagree with the GRNs. Index support (GRN line by PO line) keeps the query fast. If a measured bottleneck appears, it can be added as a controlled, reconciled summary, as with `stock_balance` (ADR-0001).
2. **Invoices are matched at header level in v1.** The invoice subtotal is compared with the accepted value of the linked GRNs. Line-level matching needs `supplier_invoice_item` and a mapping from invoice lines to PO lines, which is a genuine v2 extension and is listed as such.
3. **Posted documents never change.** The invoice-to-GRN association is a separate link table (UNIQUE on the GRN), so linking an invoice does not modify a posted GRN. Corrections use reversals (BR-PRO-18).
4. **A GRN references a PO.** One consistent chain makes fill rate, lead time and price variance measurable. Unplanned deliveries are handled by creating the PO and receipt in one step.
5. **The GRN stores its location and is bound to the PO's receiving location by a composite foreign key** `(purchase_order_id, location_id)` referencing `purchase_order(purchase_order_id, receiving_location_id)`. This keeps the value consistent without a join and lets Row-Level Security filter receipts by location directly.

## Consequences
- Fewer update anomalies; more reliance on views for PO status reporting.
- Price and quantity discrepancies are traceable per document.
- Split invoicing of one delivery across two invoices is not supported in v1 (accepted limitation).
- The composite foreign key requires a UNIQUE constraint on `purchase_order(purchase_order_id, receiving_location_id)`, to be created in the physical design.
