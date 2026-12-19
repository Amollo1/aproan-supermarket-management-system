# Data Dictionary, Module 4B: Returns, Fiscal Documents and Offline Sync

**Domains:** as before (`id`, `code`, `text`, `money` = NUMERIC(12,2), `qty` = NUMERIC(12,3), `uuid`, `json` = JSONB, `bool`, `int`, `timestamp`).
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed columns. `sale_return`, `sale_return_item` and `return_refund` are immutable once posted (BR-SAL-31); `fiscal_document`, `sync_batch` and `sync_batch_item` change state by design.

## sale_return
A return or a void.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| return_id | id | N | PK | |
| client_uuid | uuid | N | UK | Idempotency key for offline sync |
| return_number | text | N | UK* terminal_id | Issued by the terminal (BR-SAL-32) |
| return_type | code | N | | RETURN or VOID |
| sale_id | id | N | FK sale | The original sale |
| shift_id | id | N | FK shift | Shift in which the return was processed; composite FK with terminal_id and location_id |
| terminal_id | id | N | FK terminal | Equals the shift's terminal |
| location_id | id | N | FK location | Equals the shift's location |
| reason_code | code | N | | DAMAGED, EXPIRED, WRONG_ITEM, CHANGED_MIND, PRICE_ERROR, CASHIER_ERROR, OTHER (CHECK, D-33) |
| reason_note | text | Y | | |
| approved_by | id | Y | FK app_user | Required for VOID and for returns outside the window; differs from the cashier (BR-SAL-25, BR-SAL-28) |
| occurred_at | timestamp | N | | Terminal time |
| received_at | timestamp | N | | Server time |
| sync_batch_id | id | Y | FK sync_batch | Null when created online |
| refund_total | money | N | | Equals line refunds and refund rows (BR-SAL-30); CHECK > 0 |

## sale_return_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| return_item_id | id | N | PK | |
| return_id | id | N | FK sale_return | |
| sale_item_id | id | N | FK sale_item, UK* return_id | The original line |
| quantity_returned | qty | N | | Greater than zero; cumulative limit in BR-SAL-06 |
| stock_condition | code | N | | RESALEABLE or DAMAGED (BR-SAL-27) |
| refund_amount | money | N | | VAT-inclusive, pro rata of the original line (BR-SAL-29) |
| tax_amount | money | N | | Tax share of the refund; not above the original tax |

## return_refund
Money paid back, one row per method (D-27).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| return_refund_id | id | N | PK | |
| return_id | id | N | FK sale_return | |
| payment_method_id | id | N | FK payment_method | |
| amount | money | N | | Greater than zero; limits in BR-SAL-26 |
| reference_code | text | Y | | M-Pesa or card reversal reference; no phone number stored (D-25) |
| override_approved_by | id | Y | FK app_user | Required when the method differs from the original payment |

## fiscal_document
Tax-authority integration record (ADR-0010). Mutable by design.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| fiscal_document_id | id | N | PK | |
| document_type | code | N | | SALE_INVOICE or CREDIT_NOTE |
| sale_id | id | Y | FK sale, UK | Set for SALE_INVOICE |
| return_id | id | Y | FK sale_return, UK | Set for CREDIT_NOTE; exactly one of the two is set (BR-FIS-01) |
| submission_status | code | N | | PENDING, SUBMITTED, ACCEPTED, REJECTED, FAILED, NOT_REQUIRED |
| attempt_count | int | N | | Zero or more |
| created_at | timestamp | N | | Created with the sale or return (BR-FIS-02) |
| last_attempt_at | timestamp | Y | | |
| submitted_at | timestamp | Y | | |
| fiscal_reference | text | Y | | Number or identifier returned by the tax system |
| qr_code_url | text | Y | | Verification link or data, if the system provides one |
| control_unit_data | text | Y | | Device or control-unit identifiers and signature, if provided |
| last_error | text | Y | | |
| response_payload | json | Y | | Raw response, so unknown specification fields are not lost |
| updated_at | timestamp | N | | |

The exact fields the tax system requires are verified in Phase 1 and only then promoted from `response_payload` to columns.

## sync_batch
One delivery of queued offline records.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| sync_batch_id | id | N | PK | |
| client_uuid | uuid | N | UK | Makes re-sending a whole batch safe (BR-OFF-05) |
| terminal_id | id | N | FK terminal | Composite FK with location_id (BR-OFF-09) |
| location_id | id | N | FK location | |
| submitted_by | id | N | FK app_user | Service account for the terminal |
| terminal_sent_at | timestamp | N | | Terminal clock at sending; server clock skew is derived |
| received_at | timestamp | N | | |
| completed_at | timestamp | Y | | |
| status | code | N | | RECEIVED, PROCESSING, COMPLETED, FAILED |
| app_version | text | Y | | Terminal software version, for support |

Counts of accepted, duplicate and rejected items are derived in `v_sync_batch_summary` (BR-OFF-04).

## sync_batch_item
One row per item received, whatever its outcome.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| sync_batch_item_id | id | N | PK | |
| sync_batch_id | id | N | FK sync_batch | |
| item_type | code | N | UK* sync_batch_id, client_uuid | SHIFT, SALE or RETURN |
| client_uuid | uuid | N | | The item's own idempotency key |
| outcome | code | N | | ACCEPTED, DUPLICATE, REJECTED |
| reject_reason_code | code | Y | | Required when REJECTED: UNKNOWN_TERMINAL, UNKNOWN_PRODUCT, INVALID_TOTAL, ORIGINAL_SALE_MISSING, MALFORMED, OTHER |
| reject_detail | text | Y | | |
| price_mismatch | bool | N | | Terminal price differs from catalogue for its price list version (BR-SAL-21) |
| shift_reopened | bool | N | | A RECONCILED shift went back to CLOSED because of this item (BR-OFF-08) |
| clock_suspect | bool | N | | Timestamp in the future or outside the shift window (BR-OFF-02) |
| shift_id | id | Y | FK shift | Set for ACCEPTED or DUPLICATE shifts |
| sale_id | id | Y | FK sale | Set for ACCEPTED or DUPLICATE sales |
| return_id | id | Y | FK sale_return | Set for ACCEPTED or DUPLICATE returns |
| payload | json | Y | | Raw item, kept only when REJECTED (BR-OFF-07) |
| processed_at | timestamp | N | | |

Constraints: at most one of the three record ids is set, and it must match `item_type`; REJECTED requires a reason code, a payload and no record id.
