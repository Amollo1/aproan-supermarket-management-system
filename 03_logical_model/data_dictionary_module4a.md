# Data Dictionary, Module 4A: Sales Core

**Domains:** as before (`id`, `code`, `text`, `money` = NUMERIC(12,2), `qty` = NUMERIC(12,3), `cost` = NUMERIC(14,4), `pct` = NUMERIC(5,2), `uuid`, `bool`, `date`, `timestamp`).
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed columns. Posted sale rows are immutable (BR-SAL-05).

## payment_method
Reference data.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| payment_method_id | id | N | PK | |
| method_code | code | N | UK | CASH, MPESA, CARD |
| name | text | N | | |
| is_cash | bool | N | | True only for CASH; drives till reconciliation |
| requires_reference | bool | N | | True for MPESA and CARD (BR-SAL-17) |
| reference_is_unique | bool | N | | True for MPESA (BR-SAL-11) |
| is_active | bool | N | | |

## shift
A cashier's working session on one terminal. Unlike a sale, a shift changes status over its life.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| shift_id | id | N | PK | Also in a unique triple with terminal_id and location_id |
| client_uuid | uuid | N | UK | Idempotency key; the terminal supplies it, the server generates it for online shifts (D-22) |
| terminal_id | id | N | FK terminal | Composite FK with location_id (BR-SAL-18) |
| location_id | id | N | FK location | Must equal the terminal's location |
| cashier_id | id | N | FK app_user | One cashier per shift |
| business_date | date | N | | Africa/Nairobi date on which the shift opened; used for daily reports |
| opened_at | timestamp | N | | |
| opening_float | money | N | | Cash in the drawer at opening; CHECK >= 0 |
| closed_at | timestamp | Y | | Null while OPEN |
| closing_cash_counted | money | Y | | Counted at close |
| declared_sale_count | int | Y | | Number of sales the terminal made in this shift; basis of BR-SAL-23 |
| status | code | N | | OPEN, CLOSED, RECONCILED |
| reconciled_by | id | Y | FK app_user | Manager who reviewed the variance |
| reconciled_at | timestamp | Y | | |
| variance_note | text | Y | | Explanation of any cash difference |

Partial unique indexes: one OPEN shift per terminal, one OPEN shift per cashier (BR-SAL-12). Expected cash and variance are **derived** in `v_shift_reconciliation`.

## sale
The sale header. Immutable once posted.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| sale_id | id | N | PK | |
| client_uuid | uuid | N | UK | Idempotency key for offline sync (BR-OFF-01) |
| receipt_number | text | N | UK* terminal_id | Issued by the terminal, includes the terminal code (BR-SAL-22) |
| shift_id | id | N | FK shift | Composite FK with terminal_id and location_id |
| terminal_id | id | N | FK terminal | Equals the shift's terminal |
| location_id | id | N | FK location | Equals the shift's location; used by Row-Level Security |
| customer_id | id | Y | FK customer | Module 5; null for anonymous sales |
| sales_channel | code | N | | IN_STORE in v1 (CHECK); v2 extends |
| occurred_at | timestamp | N | | When the sale happened on the terminal |
| received_at | timestamp | N | | When the server stored it; not before occurred_at beyond clock-skew tolerance (BR-OFF-02) |
| sync_batch_id | id | Y | FK sync_batch | Null when created online; set when delivered by offline sync (4B) |
| price_list_version_id | id | N | FK price_list_version | Price list the terminal held (BR-OFF-03) |
| total_amount | money | N | | VAT-inclusive; equals the sum of line totals (BR-SAL-13); CHECK > 0 |

## sale_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| sale_item_id | id | N | PK | |
| sale_id | id | N | FK sale | |
| line_number | int | N | UK* sale_id | Position on the receipt, starting at 1 |
| product_id | id | N | FK product | |
| quantity | qty | N | | Greater than zero; decimals only if the unit allows them |
| unit_price | money | N | | VAT-inclusive price charged, snapshot (BR-SAL-02) |
| discount_amount | money | N | | Zero or more, not above quantity x unit_price |
| discount_approved_by | id | Y | FK app_user | Required above the discount threshold (BR-SAL-20) |
| discount_reason | text | Y | | |
| line_total | money | N | | Rounded (quantity x unit_price − discount_amount), CHECK (BR-SAL-14) |
| tax_class_id | id | N | FK tax_class | Class applied at the time of sale |
| tax_rate_percent | pct | N | | Rate applied at the time of sale |
| tax_amount | money | N | | Tax contained in line_total (BR-SAL-15) |
| cost_amount | cost | N | | Cost of goods sold for this line, from the SALE movements (BR-SAL-24, ADR-0005) |

## payment
Money received for a sale. Refunds are not here (D-24).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| payment_id | id | N | PK | |
| sale_id | id | N | FK sale | |
| payment_method_id | id | N | FK payment_method | |
| amount | money | N | | Amount applied to the sale; greater than zero. All payments of a sale sum to `total_amount` (BR-SAL-03) |
| amount_tendered | money | Y | | Cash handed over; only for cash methods, at least `amount` (BR-SAL-16). Change = tendered − amount, derived |
| reference_code | text | Y | | M-Pesa transaction code or card approval code. No phone number is stored (D-25) |

Unique `(payment_method_id, reference_code)` only where the method has `reference_is_unique`.
