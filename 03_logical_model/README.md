# Logical Model

The logical model adds **attributes, keys, cardinality and optionality** but stays independent of PostgreSQL specifics (exact types, indexes and schemas arrive in Phase 3).

## Delivery by module
| Module | Status | File |
|---|---|---|
| 1. Administration and Catalogue | Confirmed | `module1_admin_catalogue.md` |
| 2. Inventory | Confirmed | `module2_inventory.md` |
| 3. Procurement | Confirmed | `module3_procurement.md` |
| 4A. Sales core (shifts, sales, lines, payments) | Confirmed | `module4a_sales_core.md` |
| 4B. Returns, voids, fiscal documents, sync batches | Confirmed | `module4b_returns_fiscal_sync.md` |
| 5. Customers and Loyalty | Draft, awaiting review | `module5_customers_loyalty.md` |

Cross-cutting: `normalization_notes.md` (grows with each module), `data_dictionary_module1.md`, `data_dictionary_module2.md` and `data_dictionary_module3.md` and `data_dictionary_module4a.md` and `data_dictionary_module4b.md` and `data_dictionary_module5.md` (one per module).

## Notation
- **PK** primary key, **FK** foreign key, **UK** unique key (alternate key).
- Optionality is shown in the relationship line: `o` on the near side means optional ("zero"), `|` means mandatory.
- Domains (`id`, `code`, `text`, `money`, `qty`, `bool`, `date`, `timestamp`, `json`) map to PostgreSQL types in Phase 3, following ADR-0004.
- Every table has a surrogate `BIGINT` identity key plus any natural keys as UNIQUE.

## Cut list (if scope must shrink, remove in this order)
1. `supplier_product` (supplier terms; PO lines can carry price directly)
2. `supplier_invoice_receipt` (match invoices to POs only)
3. `stock_adjustment_item` (one product per adjustment)
4. `adjustment_reason` (use a CHECK list)
5. `price_list_version` (derive from timestamps; weakens offline traceability, so cut last)

## Entity count
The model now has **53 entities** (49 planned, plus `return_refund` and `sync_batch_item` from Module 4B and `customer_consent` and `loyalty_rule` from Module 5). Cut-list order is unchanged.
