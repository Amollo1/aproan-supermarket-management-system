# Logical Model, Module 3: Procurement
**Status:** Decisions D-14 to D-19 confirmed (accept all recommendations), 2026-12-18 | **Related:** BRD FR-PRO; rules BR-PRO; ADR-0003, ADR-0005, ADR-0006, ADR-0007
**Depends on:** Module 1 (`product`, `location`, `app_user`) and Module 2 (`batch`, `stock_movement`).

## 1. How the procurement chain works
```
supplier_product (agreed terms)
      -> purchase_order + items (what we asked for, at what price)
            -> goods_receipt + items (what actually arrived, accepted or rejected)
                  -> stock_movement RECEIPT (Module 2)
                  -> supplier_invoice (what the supplier bills for those receipts)
```
Each step is a separate document, so differences between ordered, received and invoiced quantities and prices are visible instead of overwritten. Comparing the three is the classic **three-way match**; in v1 the invoice is matched at header (total) level (D-17).

### How the hybrid supply flow (ADR-0003) appears in the tables
| Route | PO receiving location | After the GRN | Typical goods |
|---|---|---|---|
| Via warehouse | a WAREHOUSE | Stock sits at the warehouse; a **transfer** (Module 2) sends it to branches | Flour, sugar, oil, soap, drinks |
| Direct to branch (DSD) | a BRANCH | Stock is at the branch as soon as the GRN posts | Bread, milk, eggs, produce |

No separate tables are needed. The route is just the type of location on the PO. `category.default_supply_route` (Module 1) is the *expected* route; ordering against it is reported, not blocked (BR-PRO-04, view `v_po_route_exceptions`).

### Worked example: one PO, two deliveries, one invoice
| Day | Document | Status | Detail |
|---|---|---|---|
| 0 | PO-0001 issued to supplier, receiving at warehouse | ISSUED | 200 bags flour at 200.00 each (VAT-exclusive), expected Day 3 |
| 4 | GRN-0001 posted | PO becomes PARTIALLY_RECEIVED | 120 delivered, 2 rejected (torn bags), **118 accepted**. One RECEIPT movement of +118 at cost 200.0000 |
| 6 | GRN-0002 posted | PO becomes CLOSED | 82 delivered, 0 rejected. One RECEIPT movement of +82 |
| 8 | Supplier invoice INV-5521 recorded | RECORDED, then MATCHED | Subtotal 40,000.00 equals 200 accepted x 200.00, so it matches. Both GRNs linked |

Derived results: fill rate = 200 accepted / 200 ordered = 100%; first delivery was 1 day late (Day 4 against expected Day 3); lead time to first delivery 4 days, to completion 6 days. The 2 rejected bags create no stock movement, because only accepted goods enter stock.

## 2A. Suppliers and purchase orders
```mermaid
erDiagram
    supplier ||--o{ supplier_product : supplies
    product ||--o{ supplier_product : sourced_from
    supplier ||--o{ purchase_order : receives
    location ||--o{ purchase_order : delivered_to
    app_user ||--o{ purchase_order : raised_by
    purchase_order ||--|{ purchase_order_item : lists
    product ||--o{ purchase_order_item : ordered_as

    supplier {
        bigint supplier_id PK
        string supplier_code UK
        string name
        string contact_name "nullable"
        string phone "nullable, E.164"
        string email "nullable"
        string kra_pin "nullable, business tax id"
        string address_line "nullable"
        int payment_terms_days
        boolean is_active
    }
    supplier_product {
        bigint supplier_product_id PK
        bigint supplier_id FK
        bigint product_id FK
        string supplier_sku "nullable"
        decimal unit_price "VAT-exclusive cost"
        int lead_time_days
        decimal min_order_quantity "nullable"
        boolean is_preferred
        date effective_from
        date effective_to "nullable"
    }
    purchase_order {
        bigint purchase_order_id PK
        string po_number UK
        bigint supplier_id FK
        bigint receiving_location_id FK
        string status "DRAFT, ISSUED, PARTIALLY_RECEIVED, CLOSED, CANCELLED"
        date order_date
        date expected_delivery_date "nullable"
        bigint created_by FK "app_user"
        timestamp created_at
        bigint approved_by FK "nullable, differs from creator"
        timestamp approved_at "nullable"
        timestamp issued_at "nullable"
        string close_note "nullable"
        string notes "nullable"
    }
    purchase_order_item {
        bigint po_item_id PK
        bigint purchase_order_id FK
        bigint product_id FK "UK with purchase_order_id"
        decimal quantity_ordered
        decimal unit_price "VAT-exclusive snapshot"
    }
```

## 2B. Receiving and invoicing
```mermaid
erDiagram
    purchase_order ||--o{ goods_receipt : fulfilled_by
    location ||--o{ goods_receipt : at
    goods_receipt ||--|{ goods_receipt_item : lists
    purchase_order_item ||--o{ goods_receipt_item : received_as
    batch |o--o{ goods_receipt_item : creates
    goods_receipt_item |o--o{ stock_movement : posts
    app_user ||--o{ goods_receipt : received_by
    supplier ||--o{ supplier_invoice : issues
    supplier_invoice ||--|{ supplier_invoice_receipt : covers
    goods_receipt ||--o| supplier_invoice_receipt : invoiced_by

    goods_receipt {
        bigint goods_receipt_id PK
        string grn_number UK
        bigint purchase_order_id FK
        bigint location_id FK "equals PO receiving location"
        string status "DRAFT, POSTED, REVERSED"
        bigint received_by FK "app_user"
        timestamp received_at
        string delivery_note_number "nullable"
        timestamp posted_at "nullable"
        string notes "nullable"
    }
    goods_receipt_item {
        bigint grn_item_id PK
        bigint goods_receipt_id FK
        bigint po_item_id FK
        bigint batch_id FK "nullable, required if batch tracked"
        decimal quantity_received
        decimal quantity_rejected
        string rejection_reason "nullable"
        decimal unit_cost "VAT-exclusive, becomes movement cost"
    }
    supplier_invoice {
        bigint supplier_invoice_id PK
        bigint supplier_id FK
        string invoice_number "UK with supplier_id"
        date invoice_date
        date due_date "nullable"
        decimal subtotal_amount
        decimal tax_amount
        decimal total_amount "subtotal plus tax"
        string fiscal_reference "nullable, supplier eTIMS reference"
        string status "RECORDED, MATCHED, DISPUTED, CANCELLED"
        bigint recorded_by FK "app_user"
        timestamp recorded_at
        timestamp matched_at "nullable"
        string notes "nullable"
    }
    supplier_invoice_receipt {
        bigint supplier_invoice_id PK, FK
        bigint goods_receipt_id PK, FK "also UK"
    }
    batch {
        bigint batch_id PK "Module 2"
    }
    stock_movement {
        bigint movement_id PK "Module 2"
    }
```

### Relationship reading guide
| Relationship | Cardinality | Notes |
|---|---|---|
| supplier to supplier_product | 1 : many | Price history per supplier and product via effective dates |
| purchase_order to item | 1 : many (at least one) | One line per product per PO |
| purchase_order to goods_receipt | 1 : many | Partial deliveries mean several GRNs per PO |
| goods_receipt_item to po_item | many : 1 | The product comes **only** through the PO line (no product_id on the receipt line, to avoid contradiction) |
| goods_receipt_item to stock_movement | 1 : 0..many | A line posts one RECEIPT movement per accepted batch quantity (Module 2, ADR-0006) |
| supplier_invoice to goods_receipt | 1 : many via link table | A GRN appears in **at most one** invoice (UNIQUE), an invoice may cover several GRNs |

## 3. Rules added or changed by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-PRO-04 | **Changed.** Ordering a WAREHOUSE-route category directly into a BRANCH (or the reverse) is allowed but reported | View `v_po_route_exceptions` |
| BR-PRO-07 | A PO can be ISSUED only with an approver different from its creator | DB (CHECK) + PROC |
| BR-PRO-08 | A GRN's location equals its PO's receiving location | DB (composite FK) |
| BR-PRO-09 | A GRN can be posted only while the PO is ISSUED or PARTIALLY_RECEIVED (extends BR-PRO-06) | PROC |
| BR-PRO-10 | PO line price is copied from `supplier_product` at order time; later price changes never alter an issued PO | DB design |
| BR-PRO-11 | Rejected quantity cannot exceed received quantity; a rejection needs a reason; **only accepted quantity** (received minus rejected) creates stock | DB (CHECK) + PROC |
| BR-PRO-12 | Lines for batch-tracked products need a batch with expiry date, and the expiry must be after the received date (extends BR-INV-06) | PROC |
| BR-PRO-13 | Invoice total equals subtotal plus tax; the invoice number is unique per supplier (duplicate-invoice protection) | DB (CHECK, UNIQUE) |
| BR-PRO-14 | Invoice links only to POSTED GRNs of the same supplier; a GRN links to at most one invoice | DB (UNIQUE) + PROC |
| BR-PRO-15 | An invoice is MATCHED only if its subtotal is within tolerance of the accepted value of its linked GRNs; otherwise DISPUTED. Tolerance is a documented parameter (assumption A-19) | PROC |
| BR-PRO-16 | Supplier price periods for the same supplier and product cannot overlap | DB (EXCLUDE) |
| BR-PRO-17 | At most one current preferred supplier per product | DB (partial unique index) |
| BR-PRO-18 | A POSTED GRN is corrected by reversal (REVERSAL movements, GRN status REVERSED). Reversal requires enough stock on hand, otherwise an adjustment is used (BR-INV-20) | PROC |
| BR-PRO-02 | **Clarified.** Cumulative accepted plus rejected quantity on a PO line cannot exceed ordered quantity plus the agreed tolerance | PROC |

### Assumptions added
| ID | Assumption |
|---|---|
| A-18 | Purchase prices and stock cost are **VAT-exclusive**, because input VAT is treated as recoverable (verify with an accountant; selling prices stay VAT-inclusive, A-14) |
| A-19 | Invoice matching tolerance is the smaller of 1% of the subtotal or KES 100 (placeholder to be confirmed) |

## 4. Posting a GRN (built in Phase 6)
1. Lock the PO row and check its status (BR-PRO-09).
2. Validate each line against the outstanding quantity (BR-PRO-02).
3. Create or find the batch for batch-tracked products (BR-PRO-12).
4. For each accepted quantity insert a RECEIPT movement and update the balance and moving average, locking balance rows in the Module 2 order.
5. Set the GRN to POSTED and recompute the PO status (PARTIALLY_RECEIVED or CLOSED).
6. Commit. Any failure rolls back everything.

## 5. Derived views planned (Phase 4 and 9)
| View | Answers |
|---|---|
| `v_po_line_status` | Ordered, accepted, rejected and outstanding per PO line |
| `v_supplier_performance` | Lead time, on-time delivery rate, fill rate, rejection rate (FR-PRO-05) |
| `v_price_variance` | PO price against GRN cost against current supplier price |
| `v_grn_invoice_matching` | Accepted GRN value against invoice subtotal, with tolerance result |
| `v_unbilled_receipts` | Posted GRNs with no invoice after N days (an accrued liability) |
| `v_po_route_exceptions` | POs ordering against the category's default route |
| `v_reorder_suggestions` | Products below reorder level (Module 2) with the preferred supplier, price and lead time |

## 6. Decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-14 | Tax basis of purchase prices | **VAT-exclusive** purchase prices and stock cost (A-18) | Store VAT-inclusive purchase prices |
| D-15 | Receipts without a PO | **A GRN must reference a PO** in v1. Unplanned deliveries use create-and-receive in one step, leaving a PO behind | Nullable PO plus `supplier_id` on the GRN |
| D-16 | Received quantity on a PO line | **Derived** from GRN lines, never stored (ADR-0007) | Maintained column on the PO line |
| D-17 | Invoice matching depth | **Header level** (totals); no invoice lines in v1 (ADR-0007) | `supplier_invoice_item` for line-level matching |
| D-18 | Invoice to GRN link | **Link table** with UNIQUE on the GRN, so posted GRNs never change | Nullable `supplier_invoice_id` on the GRN |
| D-19 | Location on the GRN | **Stored**, guarded by a composite foreign key to the PO's receiving location. Supports Row-Level Security without a join | Derive location through the PO |

Scope note: **supplier payments and liabilities** (paying the invoice) belong to the v2 Finance module. In v1 an invoice ends at MATCHED or DISPUTED.
