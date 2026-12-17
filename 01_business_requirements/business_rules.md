# Business Rules Catalogue

Each rule has an ID so tests (Phase 7) can reference it. **Enforcement** says where the rule lives: `DB` = constraint/type, `PROC` = stored procedure, `TRG` = trigger, `RLS` = row-level security, `APP` = application layer.

## Catalogue and pricing
| ID | Rule | Enforcement |
|---|---|---|
| BR-CAT-01 | Every product has exactly one unit of measure and one tax class | DB |
| BR-CAT-02 | A barcode maps to exactly one product | DB (UNIQUE) |
| BR-CAT-03 | Price periods for the same product and scope cannot overlap | DB (EXCLUDE using gist) |
| BR-CAT-04 | Selling price must be zero or greater; cost price must be zero or greater | DB (CHECK) |
| BR-CAT-05 | Products are deactivated, never deleted, once referenced by transactions | DB / APP |

## Inventory
| ID | Rule | Enforcement |
|---|---|---|
| BR-INV-01 | Stock movements are append-only; corrections are new reversing movements | TRG / permissions |
| BR-INV-02 | Movement quantity is never zero; sign convention is documented (+in, -out) | DB (CHECK) |
| BR-INV-03 | Balance per product, location and batch equals the sum of its movements | PROC + test |
| BR-INV-04 | Online (non-offline) sales cannot reduce stock below zero | PROC |
| BR-INV-05 | Offline sales are always accepted; negative stock raises an inventory exception | PROC |
| BR-INV-06 | Batch-tracked products require a batch with expiry date on receipt | DB / PROC |
| BR-INV-07 | Expired batches cannot be sold | PROC |
| BR-INV-08 | Where several batches exist, the earliest expiry is dispatched first | PROC |
| BR-INV-09 | A transfer deducts stock at dispatch and adds it at receipt; the difference is "in transit" | PROC |
| BR-INV-10 | A transfer cannot have identical source and destination | DB (CHECK) |
| BR-INV-11 | Adjustments require a reason code and an approver different from the requester above a threshold | PROC |

## Procurement
| ID | Rule | Enforcement |
|---|---|---|
| BR-PRO-01 | A PO has one supplier and one receiving location | DB |
| BR-PRO-02 | Cumulative received quantity on a PO line cannot exceed ordered quantity plus tolerance | PROC |
| BR-PRO-03 | Receiving a GRN creates stock movements in the same transaction | PROC |
| BR-PRO-04 | Fresh-category products may be received directly at a branch; packaged products default to the warehouse | APP / config |
| BR-PRO-05 | A supplier invoice references one or more GRNs; amounts must reconcile within tolerance | PROC |
| BR-PRO-06 | A cancelled or closed PO cannot receive further goods | PROC |

## Sales and payments
| ID | Rule | Enforcement |
|---|---|---|
| BR-SAL-01 | A sale must have at least one line | PROC |
| BR-SAL-02 | The price and tax charged are copied onto each sale line and never recomputed from current prices | DB design |
| BR-SAL-03 | Sum of payments equals sale total (cash change recorded explicitly) | PROC |
| BR-SAL-04 | A sale, its payments and its stock movements succeed or fail together | PROC (transaction) |
| BR-SAL-05 | Completed sales are never updated or deleted; void or return creates a new linked record | TRG / permissions |
| BR-SAL-06 | A return references an original sale line; returned quantity cannot exceed sold minus already returned | PROC |
| BR-SAL-07 | Returned goods go back to saleable stock or to damaged/write-off, as selected | PROC |
| BR-SAL-08 | Receipt numbers are unique per location and terminal | DB (UNIQUE) |
| BR-SAL-09 | Every sale occurs inside an open shift on a registered terminal | PROC |
| BR-SAL-10 | Discounts above a threshold require a supervisor | APP / PROC |
| BR-SAL-11 | M-Pesa payments store the transaction code; the code is unique | DB (UNIQUE) |

## Offline and sync
| ID | Rule | Enforcement |
|---|---|---|
| BR-OFF-01 | Each offline sale carries a client UUID; a repeated UUID is ignored and reported as duplicate | DB (UNIQUE) + PROC |
| BR-OFF-02 | occurred_at is set by the terminal; received_at by the server; occurred_at cannot be in the future beyond clock-skew tolerance | PROC |
| BR-OFF-03 | Each sale records the price list version used by the terminal | DB |
| BR-OFF-04 | Every sync attempt creates a sync batch record with counts accepted, duplicate and rejected | PROC |

## Customers and privacy
| ID | Rule | Enforcement |
|---|---|---|
| BR-CUS-01 | A customer record requires recorded consent for data processing | DB / APP |
| BR-CUS-02 | Loyalty balance equals the sum of loyalty ledger entries | PROC + test |
| BR-CUS-03 | Phone numbers are stored in one normalised format (E.164) | DB (CHECK) |

## Security and audit
| ID | Rule | Enforcement |
|---|---|---|
| BR-SEC-01 | Branch users can only read and write rows for their assigned locations | RLS |
| BR-SEC-02 | Head office roles can read all locations | RLS |
| BR-SEC-03 | Application roles have no DDL rights; no shared logins | Roles |
| BR-SEC-04 | Changes to prices, roles, adjustments and voids are written to the audit log | TRG |
