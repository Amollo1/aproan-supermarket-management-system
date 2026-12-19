# Logical Model, Module 4A: Sales Core
**Status:** Decisions D-20 to D-26 confirmed 2026-12-18; D-24 (refunds) is revised by D-27 in module 4B | **Related:** BRD FR-SAL, FR-OFF; rules BR-SAL, BR-OFF; ADR-0002, ADR-0005, ADR-0006, ADR-0008
**Scope of 4A:** payment methods, shifts, sales, sale lines, payments. **Module 4B (next):** returns and voids, refunds, fiscal documents (eTIMS status) and offline sync batches. Entities from 4B and Module 5 appear here only as stubs.
**Depends on:** Module 1 (`terminal`, `location`, `app_user`, `product`, `tax_class`, `price_list_version`) and Module 2 (`stock_movement`).

## 1. How a sale is recorded
A sale is an **immutable event** (ADR-0008): once posted it is never updated or deleted. Everything that can change later (a return, a void, an eTIMS submission result) is a separate record that points back to the sale. That is why the sale has no status column.

Prices, tax and cost are **copied onto the sale line** at the moment of sale, so history survives later price, tax or cost changes (BR-SAL-02).

### Worked example: one till, one sale
Kisumu branch, terminal T01. Cashier opens a shift with a float of 5,000.00. One customer buys:

| Line | Product | Qty | unit_price (VAT-incl.) | discount | line_total | cost_amount |
|---|---|---|---|---|---|---|
| 1 | Wheat flour 2 kg | 2 | 245.00 | 0.00 | 490.00 | 406.6666 (2 x 203.3333) |
| 2 | Sugar 1 kg | 1 | 190.00 | 0.00 | 190.00 | 165.0000 |
| 3 | Bread 400 g | 1 | 60.00 | 0.00 | 60.00 | 48.0000 |

`total_amount` = 740.00. The customer splits payment:

| Payment | Method | amount (applied) | amount_tendered | Change | reference_code |
|---|---|---|---|---|---|
| 1 | M-PESA | 500.00 | null | | synthetic transaction code |
| 2 | CASH | 240.00 | 300.00 | 60.00 (derived) | null |

Check: 500.00 + 240.00 = 740.00 = `total_amount` (BR-SAL-03). Each line also stores its `tax_class_id`, `tax_rate_percent` and `tax_amount`, omitted here because the rates are verified in Phase 1, not assumed.

**Till reconciliation at close:** expected cash = opening float 5,000.00 + cash payments 240.00 − cash refunds 0.00 = 5,240.00. If the cashier counts 5,240.00 the variance is zero. M-Pesa and card never enter the cash drawer, which is why `payment_method.is_cash` exists.

## 2. Logical ERD
```mermaid
erDiagram
    terminal ||--o{ shift : runs
    app_user ||--o{ shift : cashier_of
    shift ||--o{ sale : contains
    location ||--o{ sale : at
    customer |o--o{ sale : buys
    price_list_version ||--o{ sale : priced_with
    sync_batch |o--o{ sale : delivered_in
    sale ||--|{ sale_item : lists
    product ||--o{ sale_item : sold_as
    tax_class ||--o{ sale_item : taxed_as
    sale_item |o--o{ stock_movement : posts
    sale ||--|{ payment : settled_by
    payment_method ||--o{ payment : type_of

    payment_method {
        bigint payment_method_id PK
        string method_code UK "CASH, MPESA, CARD"
        string name
        boolean is_cash "affects the cash drawer"
        boolean requires_reference
        boolean reference_is_unique
        boolean is_active
    }
    shift {
        bigint shift_id PK
        uuid client_uuid UK
        bigint terminal_id FK "composite FK with location_id"
        bigint location_id FK
        bigint cashier_id FK "app_user"
        date business_date "Africa/Nairobi date opened"
        timestamp opened_at
        decimal opening_float
        timestamp closed_at "nullable"
        decimal closing_cash_counted "nullable"
        int declared_sale_count "nullable, from terminal at close"
        string status "OPEN, CLOSED, RECONCILED"
        bigint reconciled_by FK "nullable, app_user"
        timestamp reconciled_at "nullable"
        string variance_note "nullable"
    }
    sale {
        bigint sale_id PK
        uuid client_uuid UK "idempotency key"
        string receipt_number "UK with terminal_id"
        bigint shift_id FK "composite FK with terminal_id and location_id"
        bigint terminal_id FK
        bigint location_id FK
        bigint customer_id FK "nullable"
        string sales_channel "IN_STORE only in v1"
        timestamp occurred_at "terminal time"
        timestamp received_at "server time"
        bigint sync_batch_id FK "nullable, null means created online"
        bigint price_list_version_id FK
        decimal total_amount "VAT-inclusive"
    }
    sale_item {
        bigint sale_item_id PK
        bigint sale_id FK
        int line_number "UK with sale_id"
        bigint product_id FK
        decimal quantity
        decimal unit_price "VAT-inclusive snapshot"
        decimal discount_amount
        bigint discount_approved_by FK "nullable, app_user"
        string discount_reason "nullable"
        decimal line_total "after discount, VAT-inclusive"
        bigint tax_class_id FK "snapshot"
        decimal tax_rate_percent "snapshot"
        decimal tax_amount "included in line_total"
        decimal cost_amount "cost of goods, snapshot"
    }
    payment {
        bigint payment_id PK
        bigint sale_id FK
        bigint payment_method_id FK
        decimal amount "applied to the sale"
        decimal amount_tendered "nullable, cash only"
        string reference_code "nullable, M-Pesa code or card approval"
    }
    terminal {
        bigint terminal_id PK "Module 1"
    }
    customer {
        bigint customer_id PK "Module 5"
    }
    sync_batch {
        bigint sync_batch_id PK "Module 4B"
    }
    stock_movement {
        bigint movement_id PK "Module 2"
    }
```

### Relationship reading guide
| Relationship | Cardinality | Notes |
|---|---|---|
| terminal to shift | 1 : many | At most one **OPEN** shift per terminal (BR-SAL-12) |
| app_user to shift | 1 : many | One cashier per shift; the cashier of a sale is derived through its shift (D-26) |
| shift to sale | 1 : many | Terminal and location on the sale are bound to the shift by a composite foreign key (D-21) |
| customer to sale | 0..1 : many | Anonymous sales are normal; consent rules in Module 5 |
| sync_batch to sale | 0..1 : many | Null means the sale reached the server directly; non-null means it arrived by offline sync |
| sale to sale_item | 1 : many (at least one) | BR-SAL-01 |
| sale_item to stock_movement | 1 : 0..many | A line sold from two batches creates two SALE movements (Module 2, FEFO) |
| sale to payment | 1 : many (at least one) | Split payments |

## 3. Rules added or changed by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-SAL-09 | **Clarified.** Every sale belongs to a shift, and its `occurred_at` falls inside that shift's window (open to close). A late offline sale for an already closed shift is accepted | PROC |
| BR-SAL-12 | One OPEN shift per terminal and one OPEN shift per cashier | DB (partial unique indexes) |
| BR-SAL-13 | `sale.total_amount` equals the sum of its line totals | PROC + reconciliation test |
| BR-SAL-14 | `line_total` = quantity x unit_price − discount_amount, rounded to 2 decimals (one rounding rule, held in a single function) | DB (CHECK) |
| BR-SAL-15 | `tax_amount` is the tax contained in the VAT-inclusive `line_total` at `tax_rate_percent`, rounded to 2 decimals. The exact calculation must be confirmed against KRA eTIMS rules (Phase 1 checklist) | DB (CHECK) |
| BR-SAL-16 | `amount_tendered` exists only for cash payments and must be at least `amount`; change is derived, never stored | PROC |
| BR-SAL-17 | A payment method flagged `requires_reference` needs a `reference_code` | PROC |
| BR-SAL-11 | **Clarified.** Reference codes are unique per payment method where the method is flagged `reference_is_unique` (M-Pesa yes; card approval codes can repeat) | DB (partial unique index) |
| BR-SAL-18 | A sale's shift, terminal and location are mutually consistent | DB (composite FKs) |
| BR-SAL-19 | A sale for a shift that is already RECONCILED is still accepted; the shift reverts to CLOSED for re-review (mechanism in 4B) | PROC |
| BR-SAL-20 | A discount above the configured threshold needs `discount_approved_by`, different from the cashier. Extends BR-SAL-10 | PROC |
| BR-SAL-21 | A line's `unit_price` is accepted as the terminal sent it. If it differs from the catalogue price for the stated price list version, it is flagged (mechanism in 4B) | PROC |
| BR-SAL-22 | Receipt numbers are issued by the terminal in sequence, include the terminal code, and are unique per terminal. Gaps are reported, never silently filled | DB (UNIQUE) + view `v_receipt_gaps` |
| BR-SAL-23 | A shift is RECONCILED only when the number of sales received equals `declared_sale_count` from the terminal, so unsynced offline sales cannot hide in a reconciled till | PROC |
| BR-SAL-05 | **Clarified.** Sales, lines and payments are never updated or deleted; permissions and a trigger block both | TRG / permissions |
| BR-SAL-24 | `cost_amount` is the cost of goods taken from the SALE movements when the sale is posted. For an offline sale it reflects the average cost at **posting time**, not `occurred_at` (accepted limitation) | PROC |

### Constraints this module needs from earlier modules (Phase 3 tasks)
- `terminal`: UNIQUE `(terminal_id, location_id)`, to support the composite foreign key.
- `shift`: UNIQUE `(shift_id, terminal_id, location_id)`, referenced by `sale`.
- `shift` has a composite FK `(terminal_id, location_id)` to `terminal`.
- `payment_method` seeds: CASH (is_cash true), MPESA (requires_reference, reference_is_unique), CARD (requires_reference).

## 4. Posting an online sale (built in Phase 6)
1. Resolve products and prices; check an OPEN shift exists on the terminal.
2. Open the transaction; for each line, in ascending product_id order, lock balance rows and allocate batches by earliest expiry (Module 2, section 4).
3. If stock is short, roll back and tell the cashier (BR-INV-04).
4. Insert `sale`, `sale_item` rows (with tax and cost snapshots) and `payment` rows; insert the SALE movements and update balances.
5. Check payments equal the total (BR-SAL-03); commit. Any failure rolls back everything (BR-SAL-04).

An offline sale takes the same path from step 4 onward, with the stock check replaced by an exception when stock is short (BR-INV-05).

## 5. Derived views planned (Phase 4 and 9)
| View | Answers |
|---|---|
| `v_daily_sales` | Sales, items and revenue per location and business date, by category and payment method |
| `v_shift_reconciliation` | Expected cash, counted cash and variance per shift (expected includes refunds from 4B) |
| `v_sales_margin` | Revenue, tax, cost and gross margin by product, category and branch |
| `v_payment_mix` | Share of cash, M-Pesa and card by branch and period |
| `v_receipt_gaps` | Missing receipt numbers per terminal (fraud and sync-loss control) |
| `v_offline_lag` | Delay between `occurred_at` and `received_at` for offline sales |
| `v_vat_summary` | Sales and tax by tax class and period (input to eTIMS reconciliation) |

## 6. Decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-20 | Sale status | **No status column.** Sales are immutable; a void or return is a separate record (4B). This replaces the earlier idea of a `COMPLETED/VOIDED` column | Status column plus void columns (mutates posted rows, conflicts with BR-SAL-05) |
| D-21 | Location on shift and sale | **Stored and guarded by composite foreign keys**, same technique as D-19 | Derive through terminal and shift joins |
| D-22 | Shifts and offline | Shifts carry `client_uuid` and can be created offline. Reconciliation needs received count = declared count (BR-SAL-23) | Shifts online only (a terminal that restarts offline could not sell) |
| D-23 | Stored amounts | Store `total_amount`, `line_total`, `tax_amount` and `cost_amount`. They are rounded facts or controlled redundancy with CHECKs and a reconciliation test | Derive totals on demand (slower, and rounding can differ between reports) |
| D-24 | Payments and refunds | `payment` holds **money in only**. Refunds live with the return (4B). *The "one refund method per return" part is revised by D-27: refunds get their own table* | A payment table with a direction column |
| D-25 | M-Pesa payer data | **Store the transaction code only, no phone number.** The code reconciles with the M-Pesa statement, and not storing the number minimises personal data. This corrects my earlier suggestion to store a payer reference | Store a masked phone number |
| D-26 | Cashier on a sale | **Derived from the shift** (one cashier per shift, no shared tills within a shift) | `cashier_id` on every sale |
