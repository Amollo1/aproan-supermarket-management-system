# Normalization Notes
This file grows with each module. Normalization is applied to **functional dependencies**, so for each step we state what determines what.

---
## Module 1: Administration and Catalogue

### Starting point: the "spreadsheet" view
Imagine how APROAN keeps products today, one row per product:

| sku | name | category | parent_category | brand | unit | tax_class | tax_rate | barcodes | price_nbo | price_ksm | price_msa |
|---|---|---|---|---|---|---|---|---|---|---|---|
| FLR-001 | Exe Wheat Flour 2kg | Flour | Baking | Exe | PC | STANDARD | 16 | 6161100001, 6161100002 | 245 | 250 | 252 |

Problems: repeating values in one cell, repeating column groups per branch, facts about categories and taxes copied into every product row, and no price history. These cause the three classic anomalies: **update** (change a tax rate in 4,000 rows), **insert** (cannot record a tax class with no products) and **delete** (deleting the last product loses the category).

### First normal form (1NF): atomic values, no repeating groups
| Violation | Fix |
|---|---|
| `barcodes` holds several values in one cell | New table `product_barcode`, one row per barcode |
| `price_nbo`, `price_ksm`, `price_msa` are a repeating group, and a new branch would add a column | New table `product_price`, one row per product, location and period |

Adding a branch is now an INSERT, not an ALTER TABLE. That supports objective O2 in the BRD.

### Second normal form (2NF): no partial dependency on part of a key
Relevant where a key is composite. Take the natural key of price history: `(product_id, location_id, effective_from)`.
- `selling_price` depends on all three: correct.
- If we had stored `product_name` here, it would depend only on `product_id`: a partial dependency. It stays in `product`.

The same test applies to `employee_assignment` `(employee_id, location_id, start_date)`: `position_id` depends on the whole key, while employee name does not, so name stays in `employee`.

### Third normal form (3NF): no transitive dependency
| Dependency chain | Problem | Fix |
|---|---|---|
| `sku` to `tax_class` to `tax_rate` | Rate depends on the class, not the product | `tax_class` and `tax_rate` tables |
| `sku` to `category` to `parent_category` | Parent depends on the category | Self-reference in `category` |
| `sku` to `unit` to `allows_decimal` | Decimal permission is a property of the unit | `unit_of_measure` table |
| `location` to `county` | County facts depend on the county | `county` table |

`tax_rate` is separate from `tax_class` for a different reason: the rate **changes over time**, so it needs its own effective dates. Otherwise a VAT change would overwrite history.

### Boyce-Codd normal form (BCNF)
Check: is every determinant a candidate key?
- `location`: `location_id` and `location_code` are both candidate keys. Every other attribute depends on either. Passes.
- `tax_rate`: `(tax_class_id, effective_from)` is a candidate key and determines `rate_percent`. Passes.
- `product_barcode`: `barcode` determines everything and is unique. Passes.
- `user_role`, `user_location`: all-key tables. Pass.

### Fourth normal form (4NF): independent multi-valued facts
A user has roles and a user has locations, and these are independent facts. A single table `(user_id, role_id, location_id)` would force every role to be repeated for every location (cross-product redundancy) and a user with two roles and three locations would need six rows. Two separate link tables, `user_role` and `user_location`, avoid this.

A trade-off to state honestly: this means a role applies to *all* the user's locations. If APROAN later needs "manager at Kisumu, cashier at Nairobi", the dependency is no longer independent and the design must change to `(user_id, location_id, role_id)`. Recorded as a known limitation.

### What normalization cannot express
Rules such as "price periods must not overlap" are not functional dependencies. They are enforced with constraints (EXCLUDE using gist), recorded as BR-CAT-06 and BR-CAT-07.

### Deliberate denormalization in this module
None. A deliberate denormalization appears in Module 4: `sale_item` will copy the price, tax rate and tax amount from the catalogue. That is not redundancy to remove; it is a **historical snapshot** (the value at the moment of sale), which is what business rule BR-SAL-02 requires.

### Surrogate and natural keys
Each table has a surrogate `BIGINT` key (ADR-0004) and natural identifiers (`sku`, `barcode`, `location_code`, `username`) as UNIQUE constraints. Natural keys can change or be mistyped; surrogate keys keep foreign keys stable.

---
## Module 2: Inventory

### The deliberate denormalization: `stock_balance`
`stock_balance.quantity_on_hand` can always be computed as the sum of `stock_movement.quantity` for the same product, location and batch. Storing it is **controlled redundancy**: the ledger stays the source of truth, and the balance exists for fast point-of-sale reads (ADR-0001). The cost of redundancy is the risk of drift, so we pay for it with three controls: only stored procedures write balances, balances change in the same transaction as the movement, and `v_ledger_reconciliation` plus a test detect any mismatch (BR-INV-03). `avg_unit_cost` is similarly derived from the cost history and stored for speed.

### Where each fact lives (3NF check)
| Fact | Depends on | Stored in |
|---|---|---|
| `expiry_date` | the batch | `batch`, not repeated in balances, movements or transfer lines |
| `reorder_point` | product **and** location | `reorder_level`, not on `product` (it would differ by branch) |
| Reason name and approval requirement | the reason | `adjustment_reason`, not repeated on each adjustment |
| Transfer source, destination, dates | the transfer | `stock_transfer`, not on each line |
| Product name | the product | `product` only; lines store the key |

### Derived values not stored
Transfer variance (received minus dispatched) and in-transit quantity are computed in views. Storing them would create an update anomaly whenever a quantity is corrected.

### Controlled redundancy inside `stock_adjustment_item`
`quantity_change` equals `counted_quantity - system_quantity` whenever both exist. It is stored anyway because adjustments without a count (a damaged pallet) have no counted figure. A CHECK constraint keeps the three columns consistent, rather than removing the column.

### Historical snapshots (not redundancy)
`stock_movement.unit_cost` records the cost *at that moment*. It will differ from `stock_balance.avg_unit_cost` later, which is the point: the ledger preserves history, the balance shows the present.

### BCNF and keys
- `batch`: candidate keys `batch_id` and `(product_id, batch_number)`; `expiry_date` depends on both. Passes.
- `stock_balance`: candidate keys `balance_id` and `(product_id, location_id, batch_id)`. Passes.
- `reorder_level`: determinant `(product_id, location_id)` is a candidate key. Passes.

### Nullable keys and uniqueness
`batch_id` is null for non-batch products. In standard SQL, nulls are distinct, so a plain UNIQUE would allow duplicate balance rows. PostgreSQL 15+ provides `UNIQUE NULLS NOT DISTINCT`, which treats nulls as equal. This is a real design reason for targeting PostgreSQL 16.

### What normalization cannot express here
"Exactly one source per movement", "sign matches movement type" and "source column matches type" are multi-column rules, not functional dependencies. They are enforced with CHECK constraints (BR-INV-14, BR-INV-15).

---
## Module 3: Procurement

### Starting point: the paper trail
A supplier delivery note as one flat row:

| po_number | supplier | supplier_phone | location | product | category | ordered | received | rejected | po_price | invoice_no | invoice_total |

Repeating facts: supplier details on every line, product and category on every line, invoice total on every line of the delivery. Updating a supplier phone number means editing every row ever recorded for that supplier.

### 1NF to 3NF applied
| Problem | Fix |
|---|---|
| Several products per order in one row group | `purchase_order_item`: one row per product per order |
| Supplier name and phone repeated per order | `supplier` table; orders hold `supplier_id` |
| Order header facts (supplier, location, dates) repeated on every line | `purchase_order` header and item split |
| Delivery facts repeated per product received | `goods_receipt` header and `goods_receipt_item` lines |
| Product name on receipt lines | **Not stored.** `goods_receipt_item` reaches the product through `po_item_id`; storing `product_id` as well would let a receipt line contradict its PO line |
| `invoice_total` repeated on each delivery line | `supplier_invoice` header; link table to deliveries |

### Historical snapshots, not redundancy
`purchase_order_item.unit_price` copies the price from `supplier_product` at order time, and `goods_receipt_item.unit_cost` records the actual cost at receipt. Prices change; the value at the time of the transaction is the fact (BR-PRO-10), exactly like `sale_item` will in Module 4.

### Derived values deliberately not stored
Received, accepted and outstanding quantities per PO line, line totals, fill rate, lead time, matching result, price variance. Each can be recomputed from the documents; storing them would invite update anomalies (ADR-0007).

### Controlled redundancy
`goods_receipt.location_id` repeats the PO's receiving location. It is kept because Row-Level Security and branch queries need it directly, and consistency is **guaranteed by a composite foreign key** rather than by application code. This is a safe form of denormalization: the database rejects any mismatch.

### Candidate keys and BCNF
- `purchase_order_item`: candidate keys `po_item_id` and `(purchase_order_id, product_id)`. Passes.
- `supplier_product`: natural key `(supplier_id, product_id, effective_from)` determines price and lead time. Passes.
- `supplier_invoice`: candidate keys `supplier_invoice_id` and `(supplier_id, invoice_number)`. Passes.
- `supplier_invoice_receipt`: composite key `(supplier_invoice_id, goods_receipt_id)` plus UNIQUE on `goods_receipt_id`. Because the GRN alone is already unique, the GRN **determines** the invoice, so the table behaves as a one-to-many relationship stored in a link table. This is kept as a link table on purpose (D-18) so posted GRNs are never updated, and the choice is documented here rather than hidden.

### What normalization cannot express
"At most one current preferred supplier per product", "no overlapping supplier price periods" and "rejected not above received" are constraint rules (partial unique index, EXCLUDE, CHECK), not functional dependencies.

---
## Module 4A: Sales Core

### Starting point: the flat till receipt
`receipt_no | date | cashier_name | cashier_phone | terminal | branch | county | customer_name | product | category | qty | price | vat_rate | payment_method | mpesa_code | total`

One row per product per payment, repeating everything else. Splitting it gives the usual chain: branch and county (Module 1), cashier (`app_user`), terminal, shift, then `sale` (header), `sale_item` (lines) and `payment` (money), with `payment_method` as reference data.

### Snapshots look like violations but are not
`sale_item.unit_price`, `tax_rate_percent`, `tax_class_id` and `cost_amount` appear to repeat catalogue data, which a strict 3NF reading would remove. They are kept because the functional dependency "product determines price" only holds **at a point in time**. A past sale's price is a fact about that sale. Normalizing it away would make every historical receipt change whenever a price changes, which is wrong. The test for a legitimate snapshot: *would a later change to the source be wrong to apply to this row?*

### Controlled redundancy (stored but guarded)
| Value | Derivable from | Why stored | Guard |
|---|---|---|---|
| `line_total` | quantity, unit_price, discount | Rounding is a fact on the receipt; reports must agree | CHECK, one rounding function |
| `tax_amount` | line_total, rate | eTIMS and VAT reports need the exact rounded figure | CHECK |
| `sale.total_amount` | sum of lines | Daily-sales queries skip 5.5M line rows a year; payments check against it | Procedure plus reconciliation test (BR-SAL-13) |
| `sale.location_id`, `terminal_id` | shift | Row-Level Security and branch filters without joins | Composite foreign keys |
| `shift.location_id` | terminal | Same | Composite foreign key |

### Derived values not stored
Cashier on a sale (via shift), business date of a sale (via shift), change given (tendered − amount), whether a sale was offline (`sync_batch_id` is not null), expected cash and variance per shift, margin, and whether a sale was returned (from 4B return records).

### Nullable attribute worth discussing: `amount_tendered`
It is meaningful only for cash. A strict design would put it in a `cash_payment` subtype table. Here it stays a nullable column with a rule (BR-SAL-16): one extra table for one column is not worth the joins, and the rule is easy to test. The trade-off is stated openly.

### BCNF and keys
- `sale`: candidate keys `sale_id`, `client_uuid` and `(terminal_id, receipt_number)`. Everything depends on a key. Passes.
- `sale_item`: candidate keys `sale_item_id` and `(sale_id, line_number)`. Passes.
- `shift`: candidate keys `shift_id` and `client_uuid`; `(shift_id, terminal_id, location_id)` is a **superkey** added only to be referenced by the composite foreign key. It adds no new dependency.
- `payment`: key `payment_id`; the partial unique index on the reference code is a constraint, not a determinant.

### What normalization cannot express
"One open shift per terminal", "payments sum to the total", "tendered is at least the applied amount for cash only" and "reference required for certain methods" are multi-row or cross-table rules. They are enforced by partial unique indexes, procedures and tests, and recorded as BR-SAL-12 to BR-SAL-17.

---
## Module 4B: Returns, Fiscal Documents and Offline Sync

### Starting point: the paper return slip and the sync log
Return slip: `return_no | original_receipt | cashier | product | qty | condition | refund_cash | refund_mpesa | mpesa_ref | reason`. Sync log: one text file with a line per item.

### Why a refund table, and why D-24 had to change
`refund_cash` and `refund_mpesa` are a **repeating group** (a column per method), which fails 1NF and breaks when a new method appears. The first fix, a single `refund_method_id` on the return, fails differently: it states that a return determines *one* method, which is false for a split-payment void. The fact "a return is refunded by several methods, each for an amount" is a one-to-many relationship and needs its own table, `return_refund`. A design assumption, not a typo, was the error, and it was found by testing the model against a real scenario.

### Where each fact lives
| Fact | Depends on | Stored in |
|---|---|---|
| Condition of goods (resaleable or damaged) | the **item**, not the return | `sale_return_item` |
| Reason code, approver | the return | `sale_return` |
| Reversal reference per method | the refund row | `return_refund` |
| Submission status, attempts, reference | the fiscal document | `fiscal_document` |
| Outcome and flags per item | the received item | `sync_batch_item` |

### Separation by rate of change
`fiscal_document` is split from `sale` because they change at different speeds: the sale is fixed forever at posting, the submission state changes several times. Keeping them together would force updates to an immutable record. This separation is justified by behaviour over time, not by a functional dependency.

### Controlled redundancy
| Value | Derivable from | Guard |
|---|---|---|
| `refund_amount` and `tax_amount` per line | original line and quantity returned | CHECK, one rounding function (BR-SAL-29) |
| `sale_return.refund_total` | sum of lines and of refund rows | Procedure plus reconciliation test (BR-SAL-30) |
| `sale_return.location_id`, `terminal_id` | shift | Composite foreign key |
| `sync_batch.location_id` | terminal | Composite foreign key |

### Derived, deliberately not stored
Batch counts by outcome, clock skew per batch (received minus sent), whether a sale was returned or voided, expected cash with refunds, and the time a document spent pending.

### Mutually exclusive foreign keys
`fiscal_document` (sale or return) and `sync_batch_item` (shift, sale or return) each use several nullable foreign keys with a CHECK that exactly one, or at most one, is set and that it matches the type column. This keeps real referential integrity at the cost of a few null columns (see ADR-0006).

### A deliberate JSON column
`fiscal_document.response_payload` and `sync_batch_item.payload` hold data we do not control (the tax system's response, a rejected terminal payload). Forcing them into columns before the specification is known would either lose data or require repeated migrations. Stable fields are columns; the rest stays JSON until verified.

### BCNF and keys
- `sync_batch_item`: candidate keys `sync_batch_item_id` and `(sync_batch_id, item_type, client_uuid)`. Passes.
- `fiscal_document`: candidate keys `fiscal_document_id`, `sale_id` (where set) and `return_id` (where set). Passes.
- `sale_return_item`: candidate keys `return_item_id` and `(return_id, sale_item_id)`. Passes.

### What normalization cannot express
Cumulative return limits, per-method refund limits, "void covers every line in the same shift", and "a rejected item has a payload and no record id" are cross-row or cross-table rules, enforced with procedures, CHECKs and tests (BR-SAL-06, BR-SAL-25, BR-SAL-26, BR-OFF-07).

---
## Module 5: Customers and Loyalty

### Starting point: the loyalty card sheet
`card_no | name | phone | email | sms_ok | email_ok | consent_date | points | last_purchase | segment`

### Problems and fixes
| Problem | Fix |
|---|---|
| `sms_ok`, `email_ok` is a repeating group; a new purpose means a new column, and no history of when consent changed | `customer_consent`: one row per customer, purpose and grant |
| `points` is a value that changes with every transaction and can drift | A ledger (`loyalty_transaction`) with the balance **derived** (ADR-0012) |
| `last_purchase` is computed from sales | Derived, not stored |
| `segment` is computed from behaviour | Derived in `v_customer_rfm`, not stored (a stored segment goes stale and then lies) |
| Earn and redeem rates hard-coded in staff memory or code | `loyalty_rule` with effective dates |

### Why the consent table is the correct normal form
Consent is a fact about a **customer, a purpose and a time**, so it cannot live as a column of `customer`. A column per purpose breaks 1NF (a repeating group) and loses history. This is the same pattern as `user_role` in Module 1: a many-valued fact gets its own table.

### Snapshots, not redundancy
`loyalty_transaction.basis_amount` and `loyalty_rule_id` record which spend and which rule produced the points. The points could be recomputed from the sale and the rule, but the rule changes over time and rounding is a fact, so the ledger keeps what actually happened, as `sale_item` keeps price and tax (ADR-0008).

### Derived, deliberately not stored
Points balance, last activity, segment, points liability, whether a customer is due for anonymisation.

### Mutually exclusive foreign keys
`loyalty_transaction` has four nullable source keys (`sale_id`, `payment_id`, `return_id`, `return_refund_id`) with a CHECK tying the type to the one required source (BR-CUS-12), the same pattern as ADR-0006.

### Personal data and the keys
Anonymisation clears personal columns but keeps `customer_id`. This works only because the identifier is a **surrogate key with no personal meaning**; had the phone number been the primary key, anonymising would break every foreign key. That is a concrete reason for the surrogate-key convention in ADR-0004.

### BCNF and keys
- `customer`: candidate keys `customer_id`, `loyalty_number` and `phone` (where set). Every attribute depends on them. Passes.
- `customer_consent`: key `consent_id`; `(customer_id, purpose)` is unique only among **active** rows, so it is a partial unique index, not a candidate key. Passes.
- `loyalty_rule`: key `loyalty_rule_id`; non-overlapping periods are an EXCLUDE constraint. Passes.

### What normalization cannot express
"Balance enough to redeem", "type, sign and source agree", "no overlapping rule periods" and "one active consent per purpose" are constraint and procedure rules (BR-CUS-04, BR-CUS-08, BR-CUS-12, BR-CUS-13).
