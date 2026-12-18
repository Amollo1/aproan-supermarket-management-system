# Logical Model, Module 2: Inventory
**Status:** Decisions D-07 to D-13 confirmed (accept all recommendations), 2026-12-18 | **Related:** BRD FR-INV; rules BR-INV; ADR-0001, ADR-0002, ADR-0003, ADR-0005, ADR-0006
**Depends on:** Module 1 (`product`, `location`, `app_user`). Entities from Modules 3 and 4 appear below only as stubs (primary key shown) so the links are visible.

## 1. How the inventory model works
Stock changes are recorded as **movements** (the ledger). The **balance** table is a fast summary of those movements, updated in the same transaction (ADR-0001). Documents (transfers, adjustments, receipts, sales, returns) explain *why* a movement happened.

### Worked example (non-batch product, flour 2 kg)
| # | Event | movement_type | Location | Quantity | unit_cost | Balance after | Avg cost after |
|---|---|---|---|---|---|---|---|
| 1 | Receive 100 from supplier at 200.00 | RECEIPT | Warehouse | +100 | 200.0000 | 100 | 200.0000 |
| 2 | Receive 50 more at 210.00 | RECEIPT | Warehouse | +50 | 210.0000 | 150 | 203.3333 |
| 3 | Dispatch 40 to Kisumu | TRANSFER_OUT | Warehouse | -40 | 203.3333 | 110 | 203.3333 |
| 4 | Kisumu receives 40 | TRANSFER_IN | Kisumu | +40 | 203.3333 | 40 | 203.3333 |
| 5 | Kisumu sells 3 | SALE | Kisumu | -3 | 203.3333 | 37 | 203.3333 |

Row 2 shows the moving average: (100 x 200 + 50 x 210) / 150 = 203.3333. Outbound movements take the current average as their cost and do not change it. Between rows 3 and 4 the 40 units are **in transit**: they are in neither balance and are reported from the open transfer.

## 2A. Ledger, balances, batches and reorder levels
```mermaid
erDiagram
    product ||--o{ batch : lots_of
    product ||--o{ stock_balance : counted_in
    location ||--o{ stock_balance : holds
    batch |o--o{ stock_balance : splits
    product ||--o{ reorder_level : has
    location ||--o{ reorder_level : sets
    product ||--o{ stock_movement : moves
    location ||--o{ stock_movement : at
    batch |o--o{ stock_movement : of
    app_user |o--o{ stock_movement : recorded_by
    stock_movement |o--o| stock_movement : reverses
    goods_receipt_item |o--o{ stock_movement : posts
    sale_item |o--o{ stock_movement : posts
    sale_return_item |o--o{ stock_movement : posts
    stock_transfer_item |o--o{ stock_movement : posts
    stock_adjustment_item |o--o{ stock_movement : posts

    batch {
        bigint batch_id PK
        bigint product_id FK
        string batch_number "UK with product_id"
        date manufactured_on "nullable"
        date expiry_date
        timestamp created_at
    }
    stock_movement {
        bigint movement_id PK
        bigint product_id FK
        bigint location_id FK
        bigint batch_id FK "nullable"
        string movement_type "RECEIPT, SALE, RETURN_IN, RETURN_WRITE_OFF, TRANSFER_OUT, TRANSFER_IN, ADJUSTMENT, REVERSAL"
        decimal quantity "signed, never zero"
        decimal unit_cost "cost per unit at this moment"
        timestamp occurred_at "business time, set by terminal if offline"
        timestamp recorded_at "server time"
        bigint recorded_by FK "app_user, nullable for system"
        bigint goods_receipt_item_id FK "nullable"
        bigint sale_item_id FK "nullable"
        bigint sale_return_item_id FK "nullable"
        bigint transfer_item_id FK "nullable"
        bigint adjustment_item_id FK "nullable"
        bigint reverses_movement_id FK "nullable, UK"
        string note "nullable"
    }
    stock_balance {
        bigint balance_id PK
        bigint product_id FK
        bigint location_id FK
        bigint batch_id FK "nullable"
        decimal quantity_on_hand
        decimal avg_unit_cost
        timestamp updated_at
    }
    reorder_level {
        bigint reorder_level_id PK
        bigint product_id FK
        bigint location_id FK
        decimal reorder_point
        decimal reorder_quantity
        decimal max_level "nullable"
    }
    goods_receipt_item {
        bigint goods_receipt_item_id PK "Module 3"
    }
    sale_item {
        bigint sale_item_id PK "Module 4"
    }
    sale_return_item {
        bigint sale_return_item_id PK "Module 4"
    }
```

## 2B. Transfers, adjustments and exceptions
```mermaid
erDiagram
    location ||--o{ stock_transfer : sends
    location ||--o{ stock_transfer : receives
    stock_transfer ||--|{ stock_transfer_item : lists
    product ||--o{ stock_transfer_item : moves
    batch |o--o{ stock_transfer_item : of
    location ||--o{ stock_adjustment : at
    adjustment_reason ||--o{ stock_adjustment : explains
    stock_adjustment ||--|{ stock_adjustment_item : lists
    product ||--o{ stock_adjustment_item : adjusts
    batch |o--o{ stock_adjustment_item : of
    location ||--o{ inventory_exception : at
    product ||--o{ inventory_exception : concerns
    stock_movement |o--o{ inventory_exception : triggers
    stock_transfer_item |o--o{ inventory_exception : triggers

    stock_transfer {
        bigint transfer_id PK
        string transfer_number UK
        bigint source_location_id FK
        bigint destination_location_id FK "differs from source"
        string status "REQUESTED, DISPATCHED, RECEIVED, CANCELLED"
        bigint requested_by FK "app_user"
        timestamp requested_at
        bigint dispatched_by FK "nullable"
        timestamp dispatched_at "nullable"
        bigint received_by FK "nullable"
        timestamp received_at "nullable"
        string notes "nullable"
    }
    stock_transfer_item {
        bigint transfer_item_id PK
        bigint transfer_id FK
        bigint product_id FK
        bigint batch_id FK "nullable until dispatch"
        decimal quantity_requested
        decimal quantity_dispatched "nullable"
        decimal quantity_received "nullable"
    }
    adjustment_reason {
        bigint reason_id PK
        string reason_code UK "DAMAGE, EXPIRED, THEFT, COUNT_CORRECTION, SAMPLE"
        string name
        string direction_allowed "IN, OUT or BOTH"
        boolean requires_approval
    }
    stock_adjustment {
        bigint adjustment_id PK
        string adjustment_number UK
        bigint location_id FK
        bigint reason_id FK
        string status "DRAFT, PENDING_APPROVAL, POSTED, REJECTED"
        bigint requested_by FK "app_user"
        timestamp requested_at
        bigint approved_by FK "nullable, differs from requester"
        timestamp approved_at "nullable"
        timestamp posted_at "nullable"
        string notes "nullable"
    }
    stock_adjustment_item {
        bigint adjustment_item_id PK
        bigint adjustment_id FK
        bigint product_id FK
        bigint batch_id FK "nullable until posted"
        decimal system_quantity "nullable, snapshot at count"
        decimal counted_quantity "nullable"
        decimal quantity_change "signed, never zero"
    }
    inventory_exception {
        bigint exception_id PK
        string exception_type "NEGATIVE_STOCK, TRANSFER_VARIANCE, EXPIRED_SOLD, RECONCILIATION_MISMATCH"
        bigint location_id FK
        bigint product_id FK
        bigint batch_id FK "nullable"
        bigint movement_id FK "nullable"
        bigint transfer_item_id FK "nullable"
        decimal quantity "affected quantity"
        timestamp detected_at
        string status "OPEN, RESOLVED"
        bigint resolved_by FK "nullable"
        timestamp resolved_at "nullable"
        string resolution_note "nullable"
    }
```

### Relationship reading guide
| Relationship | Cardinality | Notes |
|---|---|---|
| product to batch | 1 : many | Only batch-tracked products have batches. A batch is a product lot; the same batch can sit in several locations after transfers |
| stock_balance | one row per product, location and batch | Batch is null for non-batch products. Uniqueness uses `NULLS NOT DISTINCT` (PostgreSQL 15 and later) so two null-batch rows cannot coexist |
| movement to source line | each movement has **exactly one** source line, or is a REVERSAL | Enforced with a CHECK (ADR-0006). One line can produce several movements (FEFO across batches, or a transfer's OUT and IN) |
| movement to movement | 0..1 : 0..1 | A reversal points to the movement it cancels; a movement can be reversed once (UNIQUE) |
| stock_transfer to location | two relationships | Source and destination, CHECK different (BR-INV-10) |
| inventory_exception to movement or transfer line | each exception references at least one | CHECK at least one non-null |

## 3. Rules added or changed by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-INV-12 | Batch-tracked products need a batch on every transfer line once dispatched and every adjustment line once posted. While a transfer is only REQUESTED, the batch may be null; dispatch splits the line per batch in FEFO order | PROC / CHECK |
| BR-INV-13 | Inbound movements update the balance row's moving average: new average = (on-hand x old average + quantity x cost) / (on-hand + quantity); if on-hand is zero or negative, new average = inbound cost. Outbound movements take the current average as their cost and leave it unchanged | PROC |
| BR-INV-14 | Every movement has exactly one source line, except REVERSAL, which has none and must reference the movement it cancels | DB (CHECK) |
| BR-INV-15 | Quantity sign must match type: RECEIPT, RETURN_IN, TRANSFER_IN positive; SALE, RETURN_WRITE_OFF, TRANSFER_OUT negative; ADJUSTMENT and REVERSAL either sign | DB (CHECK) |
| BR-INV-16 | A balance may go below zero only through the offline-sale path, and only together with an OPEN `NEGATIVE_STOCK` exception. There is **no CHECK >= 0** on the balance for this reason | PROC |
| BR-INV-17 | Transfer shortage or surplus creates no movement. Stock already left the source at dispatch; the variance is stored on the transfer line (received minus dispatched) and raised as a `TRANSFER_VARIANCE` exception | PROC |
| BR-INV-18 | A reversal quantity equals the negative of the original, at the same location, product and batch, and an original can be reversed once | DB (UNIQUE) + PROC |
| BR-INV-19 | Adjustments whose reason requires approval need an approver different from the requester. **Replaces BR-INV-11** (the threshold wording was unworkable without a value limit) | DB (CHECK) + PROC |
| BR-INV-20 | Posted documents (transfers once dispatched, adjustments once posted) are immutable; corrections use reversals or new documents | TRG / permissions |
| BR-INV-21 | A transfer's destination cannot be inactive, and a transfer cannot dispatch more than the source's on-hand quantity | PROC |
| BR-INV-22 | One reorder level per product and location, applied to the total on hand across batches | DB (UNIQUE) |
| BR-INV-23 | Damaged returned goods create RETURN_IN then RETURN_WRITE_OFF (net zero stock), so the loss stays visible. **Replaces RETURN_DAMAGED in `process_flows.md`** | PROC |

## 4. Concurrency design (built in Phase 6)
A sale of several lines must not oversell and must not deadlock with another terminal.
1. Look up product and price outside the transaction.
2. Open the transaction. For each line, **in ascending order of product_id**, lock the candidate balance rows with `SELECT ... FOR UPDATE`, ordered by (product_id, location_id, batch_id).
3. Choose batches by earliest expiry among non-expired rows.
4. If stock is insufficient: an online sale rolls back (BR-INV-04); an offline sale continues and writes an exception (BR-INV-05).
5. Insert movements, update balances (including average cost), insert the sale rows, commit.

Locking in a fixed order prevents two multi-line sales from waiting on each other. At the assumed volume (BR-INV-16 aside) a hot SKU is one row at one branch, so contention is low.

## 5. Derived views planned (Phase 4 and 9)
| View | Answers |
|---|---|
| `v_stock_on_hand` | Quantity and value per product and location |
| `v_stock_in_transit` | Dispatched minus received on open transfers, by route |
| `v_below_reorder` | Products under reorder point per location |
| `v_near_expiry` | Batches expiring within N days with quantity held |
| `v_ledger_reconciliation` | Balance vs sum of movements; any row returned is a defect (BR-INV-03) |
| `v_transfer_variances` | Shortages and surpluses with cost impact |

## 6. Decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-07 | How a movement links to its source document | **Five nullable foreign keys plus an exactly-one CHECK** (ADR-0006). Real referential integrity | One polymorphic `reference_type` + `reference_id` (simpler, no FK protection) |
| D-08 | Stock in transit | **Derived** from open transfers, no pseudo-location | A "IN_TRANSIT" location per route |
| D-09 | Costing method | **Moving weighted average per balance row** (ADR-0005) | FIFO cost layers (more accurate, much more complex) |
| D-10 | Negative stock | Allowed **only** through offline sales, always with an exception. No CHECK on balance | Hard CHECK >= 0 and cap offline sales (loses data) |
| D-11 | Stock reservation | **None in v1**; reservations belong with online orders (v2) | Add `quantity_reserved` now |
| D-12 | Transfer shortages | Variance stored plus exception, **no movement** (BR-INV-17) | Write the shortage off at the destination |
| D-13 | Damaged returns | RETURN_IN then RETURN_WRITE_OFF (BR-INV-23) | Skip stock entirely and book a loss |
