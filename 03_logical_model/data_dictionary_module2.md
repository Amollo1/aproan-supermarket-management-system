# Data Dictionary, Module 2: Inventory

**Domains:** as in Module 1, plus `qty` = NUMERIC(12,3) and `cost` = NUMERIC(14,4) (unit costs need more decimals than prices; see ADR-0005).
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed columns.

## batch
A supplier lot of a batch-tracked product.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| batch_id | id | N | PK | |
| product_id | id | N | FK product | Product must have `is_batch_tracked` = true |
| batch_number | text | N | UK* product_id | Lot number from the supplier label |
| manufactured_on | date | Y | | |
| expiry_date | date | N | | Mandatory for batches (BR-INV-06) |
| created_at | timestamp | N | | When first received |

## stock_movement
The ledger. Append-only (BR-INV-01).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| movement_id | id | N | PK | |
| product_id | id | N | FK product | |
| location_id | id | N | FK location | Where stock changed |
| batch_id | id | Y | FK batch | Null for non-batch products |
| movement_type | code | N | | RECEIPT, SALE, RETURN_IN, RETURN_WRITE_OFF, TRANSFER_OUT, TRANSFER_IN, ADJUSTMENT, REVERSAL |
| quantity | qty | N | | Signed; never zero; sign matches type (BR-INV-02, BR-INV-15) |
| unit_cost | cost | N | | Cost per unit: receipt cost for inbound, balance average for outbound (BR-INV-13) |
| occurred_at | timestamp | N | | When it happened (terminal time for offline sales) |
| recorded_at | timestamp | N | | Server time when stored |
| recorded_by | id | Y | FK app_user | Null for system-generated movements |
| goods_receipt_item_id | id | Y | FK goods_receipt_item | Source for RECEIPT |
| sale_item_id | id | Y | FK sale_item | Source for SALE |
| sale_return_item_id | id | Y | FK sale_return_item | Source for RETURN_IN and RETURN_WRITE_OFF |
| transfer_item_id | id | Y | FK stock_transfer_item | Source for TRANSFER_OUT and TRANSFER_IN |
| adjustment_item_id | id | Y | FK stock_adjustment_item | Source for ADJUSTMENT |
| reverses_movement_id | id | Y | FK stock_movement, UK | Set only on REVERSAL (BR-INV-18) |
| note | text | Y | | Free text, required for REVERSAL |

Constraint summary: exactly one of the five source columns is set unless the type is REVERSAL (BR-INV-14); the source column used must match the type.

## stock_balance
Maintained summary of the ledger (ADR-0001).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| balance_id | id | N | PK | |
| product_id | id | N | FK product | |
| location_id | id | N | FK location | |
| batch_id | id | Y | FK batch | Null for non-batch products |
| quantity_on_hand | qty | N | | Equals sum of movements (BR-INV-03). Negative only under BR-INV-16 |
| avg_unit_cost | cost | N | | Moving weighted average (BR-INV-13) |
| updated_at | timestamp | N | | |

Unique on (product_id, location_id, batch_id) with NULLS NOT DISTINCT.

## reorder_level
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| reorder_level_id | id | N | PK | |
| product_id | id | N | FK product, UK* location_id | |
| location_id | id | N | FK location | |
| reorder_point | qty | N | | Alert when total on hand falls to or below this |
| reorder_quantity | qty | N | | Suggested order quantity |
| max_level | qty | Y | | Optional upper target; at least reorder_point if set |

## stock_transfer
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| transfer_id | id | N | PK | |
| transfer_number | code | N | UK | Document number, e.g. TRF-NBO-WH-2026-000045 |
| source_location_id | id | N | FK location | |
| destination_location_id | id | N | FK location | Must differ from source (BR-INV-10) |
| status | code | N | | REQUESTED, DISPATCHED, RECEIVED, CANCELLED |
| requested_by | id | N | FK app_user | |
| requested_at | timestamp | N | | |
| dispatched_by | id | Y | FK app_user | Set when DISPATCHED |
| dispatched_at | timestamp | Y | | |
| received_by | id | Y | FK app_user | Set when RECEIVED |
| received_at | timestamp | Y | | |
| notes | text | Y | | |

## stock_transfer_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| transfer_item_id | id | N | PK | |
| transfer_id | id | N | FK stock_transfer | |
| product_id | id | N | FK product | |
| batch_id | id | Y | FK batch | Required once dispatched if product is batch-tracked (BR-INV-12) |
| quantity_requested | qty | N | | Greater than zero |
| quantity_dispatched | qty | Y | | Set at dispatch; not above source on-hand (BR-INV-21) |
| quantity_received | qty | Y | | Set at receipt |

Unique on (transfer_id, product_id, batch_id) with NULLS NOT DISTINCT. Variance is **derived** (received minus dispatched), never stored.

## adjustment_reason
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| reason_id | id | N | PK | |
| reason_code | code | N | UK | DAMAGE, EXPIRED, THEFT, COUNT_CORRECTION, SAMPLE, DATA_ENTRY_ERROR |
| name | text | N | | |
| direction_allowed | code | N | | IN, OUT or BOTH |
| requires_approval | bool | N | | If true, BR-INV-19 applies |

## stock_adjustment
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| adjustment_id | id | N | PK | |
| adjustment_number | code | N | UK | Document number |
| location_id | id | N | FK location | |
| reason_id | id | N | FK adjustment_reason | |
| status | code | N | | DRAFT, PENDING_APPROVAL, POSTED, REJECTED |
| requested_by | id | N | FK app_user | |
| requested_at | timestamp | N | | |
| approved_by | id | Y | FK app_user | Differs from requested_by (BR-INV-19) |
| approved_at | timestamp | Y | | |
| posted_at | timestamp | Y | | When movements were created |
| notes | text | Y | | |

## stock_adjustment_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| adjustment_item_id | id | N | PK | |
| adjustment_id | id | N | FK stock_adjustment | |
| product_id | id | N | FK product | |
| batch_id | id | Y | FK batch | Required once posted for batch-tracked products |
| system_quantity | qty | Y | | On-hand at count time |
| counted_quantity | qty | Y | | Physically counted |
| quantity_change | qty | N | | Signed, never zero. If both counts are present it must equal counted minus system (CHECK) |

## inventory_exception
Items needing management attention (ADR-0002, BR-INV-16, BR-INV-17).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| exception_id | id | N | PK | |
| exception_type | code | N | | NEGATIVE_STOCK, TRANSFER_VARIANCE, EXPIRED_SOLD, RECONCILIATION_MISMATCH |
| location_id | id | N | FK location | |
| product_id | id | N | FK product | |
| batch_id | id | Y | FK batch | |
| movement_id | id | Y | FK stock_movement | At least one of movement_id and transfer_item_id is set |
| transfer_item_id | id | Y | FK stock_transfer_item | |
| quantity | qty | N | | Quantity affected |
| detected_at | timestamp | N | | |
| status | code | N | | OPEN or RESOLVED |
| resolved_by | id | Y | FK app_user | Required when RESOLVED |
| resolved_at | timestamp | Y | | |
| resolution_note | text | Y | | Required when RESOLVED |
