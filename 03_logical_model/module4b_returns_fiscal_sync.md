# Logical Model, Module 4B: Returns, Fiscal Documents and Offline Sync
**Status:** Decisions D-27 to D-33 confirmed (accept all recommendations), 2026-12-19 | **Related:** BRD FR-SAL-03, FR-SAL-04, FR-SAL-07, FR-OFF; rules BR-SAL, BR-OFF, BR-FIS; ADR-0002, ADR-0008, ADR-0009, ADR-0010
**Depends on:** Module 4A (`sale`, `sale_item`, `shift`, `payment_method`), Module 2 (`stock_movement`), Module 1 (`terminal`, `app_user`).

## 0. A correction to decision D-24
In 4A we agreed that a refund lives on the return with **one refund method per return**. Designing voids exposed the flaw: a void of a split-payment sale (for example 500.00 M-Pesa plus 240.00 cash) must return money through **each** original method. One method per return cannot express that.
**Fix (D-27):** keep `payment` as money-in only, and give refunds their own table, `return_refund`, with one row per method. This also makes till reconciliation exact, because cash refunds are separate rows.

## 1. How returns, voids, fiscal records and sync fit together
- A **return** is a new record that points to the original sale lines. It reinstates stock, refunds money and produces a credit note. The sale itself never changes (ADR-0008).
- A **void** is a full return (`return_type = VOID`) made in the **same shift**, with supervisor approval. It reuses all the return machinery, so no extra tables exist for voids (D-28).
- A **fiscal document** records the tax-authority (eTIMS) status of each sale or credit note. It is mutable because its status changes; the sale it describes is not (ADR-0010).
- A **sync batch** is one delivery of queued offline records from a terminal. Each record gets its own **sync batch item** with an outcome (ADR-0009).

### Worked example A: a partial return
Using the sale from 4A (740.00). The customer brings back **1 of the 2 flour bags**, torn.
| Step | Record | Detail |
|---|---|---|
| 1 | `sale_return` (type RETURN) | Original sale, same branch, reason DAMAGED |
| 2 | `sale_return_item` | Flour line, quantity 1, condition DAMAGED, refund_amount = round(490.00 x 1/2, 2) = **245.00** |
| 3 | Stock (Module 2) | RETURN_IN +1 at cost 203.3333, then RETURN_WRITE_OFF -1 at 203.3333. Net stock zero, loss visible (BR-INV-23) |
| 4 | `return_refund` | CASH 245.00. The cash drawer expects 245.00 less at close |
| 5 | `fiscal_document` | CREDIT_NOTE, status PENDING |

### Worked example B: a void of a split-payment sale
Same sale, cashier error caught in the same shift. A supervisor approves.
| Step | Record | Detail |
|---|---|---|
| 1 | `sale_return` (type VOID) | All 3 lines, full quantities, `approved_by` = supervisor |
| 2 | Stock | RETURN_IN for every line, condition RESALEABLE |
| 3 | `return_refund` x 2 | MPESA 500.00 (reversal reference) and CASH 240.00. Total 740.00 equals the sale total |
| 4 | `fiscal_document` | CREDIT_NOTE, PENDING |

### Worked example C: an offline sync batch
Terminal T03 at Siaya was offline for three hours and sends 6 queued items.
| # | item_type | Outcome | Notes |
|---|---|---|---|
| 1 | SHIFT | ACCEPTED | Shift opened offline |
| 2 | SALE | ACCEPTED | |
| 3 | SALE | ACCEPTED | `price_mismatch` flagged: the terminal's price differs from the catalogue for its price list version |
| 4 | SALE | DUPLICATE | Same `client_uuid` already stored from an earlier attempt; no second sale is created |
| 5 | SALE | ACCEPTED | Belongs to a RECONCILED shift, so `shift_reopened` is set and the shift returns to CLOSED |
| 6 | RETURN | REJECTED | reason ORIGINAL_SALE_MISSING; raw payload kept so support can replay it |

The 5 valid items are **not** rolled back because item 6 failed: each item is processed in its own transaction (ADR-0009).

## 2. Logical ERD
```mermaid
erDiagram
    sale ||--o{ sale_return : returned_by
    shift ||--o{ sale_return : processed_in
    app_user |o--o{ sale_return : approved_by
    sync_batch |o--o{ sale_return : delivered_in
    sale_return ||--|{ sale_return_item : lists
    sale_item ||--o{ sale_return_item : returned_as
    sale_return ||--|{ return_refund : refunded_by
    payment_method ||--o{ return_refund : paid_via
    sale_return_item |o--o{ stock_movement : posts
    sale |o--o| fiscal_document : documented_by
    sale_return |o--o| fiscal_document : credited_by
    terminal ||--o{ sync_batch : sends
    sync_batch ||--|{ sync_batch_item : contains
    sync_batch_item }o--o| sale : refers_to
    sync_batch_item }o--o| shift : refers_to
    sync_batch_item }o--o| sale_return : refers_to

    sale_return {
        bigint return_id PK
        uuid client_uuid UK
        string return_number "UK with terminal_id"
        string return_type "RETURN or VOID"
        bigint sale_id FK "original sale"
        bigint shift_id FK "composite FK with terminal and location"
        bigint terminal_id FK
        bigint location_id FK
        string reason_code "DAMAGED, EXPIRED, WRONG_ITEM, CHANGED_MIND, PRICE_ERROR, CASHIER_ERROR, OTHER"
        string reason_note "nullable"
        bigint approved_by FK "nullable, required for VOID, differs from cashier"
        timestamp occurred_at
        timestamp received_at
        bigint sync_batch_id FK "nullable"
        decimal refund_total "equals sum of line refunds"
    }
    sale_return_item {
        bigint return_item_id PK
        bigint return_id FK
        bigint sale_item_id FK "UK with return_id"
        decimal quantity_returned
        string stock_condition "RESALEABLE or DAMAGED"
        decimal refund_amount "VAT-inclusive, pro rata"
        decimal tax_amount "tax part of the refund"
    }
    return_refund {
        bigint return_refund_id PK
        bigint return_id FK
        bigint payment_method_id FK
        decimal amount
        string reference_code "nullable, reversal code"
        bigint override_approved_by FK "nullable, app_user"
    }
    fiscal_document {
        bigint fiscal_document_id PK
        string document_type "SALE_INVOICE or CREDIT_NOTE"
        bigint sale_id FK "nullable, UK"
        bigint return_id FK "nullable, UK"
        string submission_status "PENDING, SUBMITTED, ACCEPTED, REJECTED, FAILED, NOT_REQUIRED"
        int attempt_count
        timestamp created_at
        timestamp last_attempt_at "nullable"
        timestamp submitted_at "nullable"
        string fiscal_reference "nullable"
        string qr_code_url "nullable"
        string control_unit_data "nullable"
        string last_error "nullable"
        json response_payload "nullable, raw response"
        timestamp updated_at
    }
    sync_batch {
        bigint sync_batch_id PK
        uuid client_uuid UK
        bigint terminal_id FK "composite FK with location_id"
        bigint location_id FK
        bigint submitted_by FK "app_user, service account"
        timestamp terminal_sent_at
        timestamp received_at
        timestamp completed_at "nullable"
        string status "RECEIVED, PROCESSING, COMPLETED, FAILED"
        string app_version "nullable"
    }
    sync_batch_item {
        bigint sync_batch_item_id PK
        bigint sync_batch_id FK
        string item_type "SHIFT, SALE, RETURN"
        uuid client_uuid "UK with batch and type"
        string outcome "ACCEPTED, DUPLICATE, REJECTED"
        string reject_reason_code "nullable"
        string reject_detail "nullable"
        boolean price_mismatch
        boolean shift_reopened
        boolean clock_suspect
        bigint shift_id FK "nullable"
        bigint sale_id FK "nullable"
        bigint return_id FK "nullable"
        json payload "nullable, kept only when rejected"
        timestamp processed_at
    }
    sale {
        bigint sale_id PK "Module 4A"
    }
    sale_item {
        bigint sale_item_id PK "Module 4A"
    }
    shift {
        bigint shift_id PK "Module 4A"
    }
    payment_method {
        bigint payment_method_id PK "Module 4A"
    }
    stock_movement {
        bigint movement_id PK "Module 2"
    }
    terminal {
        bigint terminal_id PK "Module 1"
    }
```

### Relationship reading guide
| Relationship | Cardinality | Notes |
|---|---|---|
| sale to sale_return | 1 : many | A sale can have several partial returns; a void is one return covering everything |
| sale_return to sale_return_item | 1 : many (at least one) | One line per original sale line, at most (UNIQUE) |
| sale_return to return_refund | 1 : many (at least one) | One row per refund method |
| sale_return_item to stock_movement | 1 : 1 or 2 | RETURN_IN always; RETURN_WRITE_OFF as well when DAMAGED |
| sale / sale_return to fiscal_document | 0..1 : 0..1 | Exactly one of the two foreign keys is set (CHECK) |
| sync_batch to sync_batch_item | 1 : many | One row per received item, whatever its outcome |
| sync_batch_item to domain record | many : 0..1 | Set for ACCEPTED and DUPLICATE items; null for REJECTED |

## 3. Rules added or changed by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-SAL-06 | **Clarified.** Returned quantity per sale line, summed over all returns, cannot exceed quantity sold. The original sale lines are locked during posting so two simultaneous returns cannot both pass | PROC (FOR UPDATE) |
| BR-SAL-25 | A VOID covers every line of the sale in full, is processed in the **same shift** as the sale, needs `approved_by` different from the cashier, and is not allowed once any return exists | PROC + CHECK |
| BR-SAL-26 | Refund per method cannot exceed what that method paid on the sale, less earlier refunds. A different method needs `override_approved_by` | PROC |
| BR-SAL-27 | Returned stock goes back to the batches of the original SALE movements (most recent allocation first), at the original cost. DAMAGED items also create RETURN_WRITE_OFF (BR-INV-23) | PROC |
| BR-SAL-28 | A return must fall within the return window (assumption A-20) or carry an approver | PROC |
| BR-SAL-29 | Line `refund_amount` = round(original line_total x quantity_returned / quantity sold, 2), and `tax_amount` is the same share of the original tax, never above it | DB (CHECK) + PROC |
| BR-SAL-30 | `refund_total` equals the sum of line refunds and the sum of `return_refund` amounts | PROC + reconciliation test |
| BR-SAL-31 | Returns and their lines and refunds are immutable like sales (extends BR-SAL-05) | TRG / permissions |
| BR-SAL-32 | Return numbers are issued by the terminal, include the terminal code, are unique per terminal and gaps are reported | DB (UNIQUE) + view |
| BR-FIS-01 | Each sale has at most one SALE_INVOICE document and each return at most one CREDIT_NOTE; exactly one of `sale_id` and `return_id` is set | DB (CHECK, UNIQUE) |
| BR-FIS-02 | The fiscal document is created in the same transaction as the sale or return, as PENDING (or NOT_REQUIRED where the rules allow), so none can be forgotten. A view lists any sale without one | PROC + view |
| BR-FIS-03 | A submission result changes only the fiscal document, never the sale or return. Handling of REJECTED documents follows the KRA specification verified in Phase 1 | PROC |
| BR-FIS-04 | Every submission attempt updates `attempt_count`, `last_attempt_at` and `last_error`; FAILED documents are retried by a background job | PROC |
| BR-OFF-05 | A whole batch can be re-sent safely: `sync_batch.client_uuid` is unique and each item is individually idempotent | DB (UNIQUE) |
| BR-OFF-06 | Items are processed in the order shifts, then sales, then returns, each in **its own transaction**. One failing item never rolls back the others | PROC |
| BR-OFF-07 | A REJECTED item keeps its raw `payload` and a reason code so support can correct and replay it; no domain row exists for it | DB (CHECK) |
| BR-OFF-08 | A sale arriving for a RECONCILED shift is accepted; the shift returns to CLOSED and the item is flagged `shift_reopened` (resolves BR-SAL-19) | PROC |
| BR-OFF-02 | **Changed.** A sale with `occurred_at` in the future beyond tolerance, or outside its shift's window, is **accepted and flagged** `clock_suspect`, not rejected. Rejecting a real sale would contradict ADR-0002 | PROC |
| BR-OFF-09 | A sync batch comes from a registered, active terminal, and its location equals the terminal's location | DB (composite FK) |
| BR-OFF-04 | **Clarified.** Batch counts (accepted, duplicate, rejected) are derived from the items, not stored | View |
| BR-SAL-21 | **Resolved.** A line price that differs from the catalogue price for the stated price list version sets `price_mismatch` on its sync item; details appear in `v_price_mismatches` | PROC + view |

### Assumptions added
| ID | Assumption |
|---|---|
| A-20 | Return window is 7 days with a receipt (placeholder to be confirmed by the business; perishable goods may be limited to damaged items) |

## 4. Posting a return (built in Phase 6)
1. Lock the original `sale_item` rows; validate quantities and the return window (BR-SAL-06, BR-SAL-28).
2. Insert the `sale_return` and its items with pro-rata refund and tax (BR-SAL-29).
3. Insert RETURN_IN movements into the original batches, plus RETURN_WRITE_OFF for damaged items; update balances.
4. Insert the `return_refund` rows (BR-SAL-26) and check the totals (BR-SAL-30).
5. Insert the CREDIT_NOTE fiscal document as PENDING (BR-FIS-02); reverse loyalty points (Module 5).
6. Commit. Any failure rolls back everything.

## 5. Derived views planned (Phase 4 and 9)
| View | Answers |
|---|---|
| `v_sale_return_status` | Per sale: not returned, partly returned, fully returned or voided |
| `v_return_analysis` | Return rate and refund value by product, branch, reason and cashier |
| `v_refund_by_method` | Refunds per payment method and shift |
| `v_shift_reconciliation` | **Updated:** expected cash = opening float + cash payments − cash refunds |
| `v_fiscal_backlog` | Documents PENDING, FAILED or REJECTED, with age |
| `v_sales_without_fiscal_document` | Control view for BR-FIS-02 |
| `v_sync_batch_summary` | Counts by outcome per batch, lag and clock skew per terminal |
| `v_sync_rejections` | Open rejected items awaiting support action |
| `v_price_mismatches` | Offline prices that differ from the catalogue |

## 6. Decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-27 | Refund structure (**revises D-24**) | **`return_refund` table**, one row per method. Needed for voids of split-payment sales | One refund method per return |
| D-28 | Voids | A void is `return_type = VOID` on `sale_return`, no separate table | A dedicated `sale_void` table |
| D-29 | Fiscal records | One mutable `fiscal_document` table with stable columns plus the raw response as JSON, so it adapts to the verified KRA specification (ADR-0010) | Hard-code the eTIMS fields now |
| D-30 | Sync logging | A `sync_batch_item` table with one row per received item, keeping the payload of rejected items | A JSON results array on the batch |
| D-31 | Sync transactions | **Per item**, with batch counts derived | One all-or-nothing transaction per batch |
| D-32 | Suspicious timestamps | **Accept and flag** (`clock_suspect`), which revises BR-OFF-02 | Reject the sale |
| D-33 | Return reasons | A CHECK list of reason codes, plus the A-20 return window as a parameter | A `return_reason` table |
