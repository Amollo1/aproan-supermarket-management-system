# Data Dictionary, Module 3: Procurement

**Domains:** as in Modules 1 and 2 (`id`, `code`, `text`, `money` = NUMERIC(12,2), `qty` = NUMERIC(12,3), `cost` = NUMERIC(14,4), `bool`, `date`, `timestamp`).
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed columns.

## supplier
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| supplier_id | id | N | PK | |
| supplier_code | code | N | UK | e.g. SUP-0012 |
| name | text | N | | Trading name |
| contact_name | text | Y | | Personal data if a sole trader |
| phone | text | Y | | E.164 |
| email | text | Y | | |
| kra_pin | text | Y | UK where not null | Business tax identifier |
| address_line | text | Y | | |
| payment_terms_days | int | N | | Days to pay after invoice date; CHECK >= 0 |
| is_active | bool | N | | Deactivate, never delete |

## supplier_product
Agreed terms and price history per supplier and product.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| supplier_product_id | id | N | PK | |
| supplier_id | id | N | FK supplier | |
| product_id | id | N | FK product | |
| supplier_sku | text | Y | | Supplier's own code |
| unit_price | cost | N | | VAT-exclusive (A-18) |
| lead_time_days | int | N | | Expected days from order to delivery |
| min_order_quantity | qty | Y | | |
| is_preferred | bool | N | | At most one current preferred per product (BR-PRO-17) |
| effective_from | date | N | | |
| effective_to | date | Y | | No overlap per supplier and product (BR-PRO-16) |

## purchase_order
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| purchase_order_id | id | N | PK | Also in a unique pair with receiving_location_id to support the GRN composite FK |
| po_number | code | N | UK | e.g. PO-NBO-WH-2026-000123 |
| supplier_id | id | N | FK supplier | |
| receiving_location_id | id | N | FK location | Warehouse or branch (hybrid supply, ADR-0003) |
| status | code | N | | DRAFT, ISSUED, PARTIALLY_RECEIVED, CLOSED, CANCELLED |
| order_date | date | N | | |
| expected_delivery_date | date | Y | | Basis for on-time measurement |
| created_by | id | N | FK app_user | |
| created_at | timestamp | N | | |
| approved_by | id | Y | FK app_user | Differs from created_by (BR-PRO-07) |
| approved_at | timestamp | Y | | |
| issued_at | timestamp | Y | | Start of lead-time measurement |
| close_note | text | Y | | Required when closed with outstanding quantity |
| notes | text | Y | | |

## purchase_order_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| po_item_id | id | N | PK | |
| purchase_order_id | id | N | FK purchase_order | |
| product_id | id | N | FK product, UK* purchase_order_id | One line per product |
| quantity_ordered | qty | N | | Greater than zero |
| unit_price | cost | N | | VAT-exclusive snapshot of the agreed price (BR-PRO-10) |

Received and outstanding quantities are **derived** (D-16).

## goods_receipt
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| goods_receipt_id | id | N | PK | |
| grn_number | code | N | UK | e.g. GRN-NBO-WH-2026-000211 |
| purchase_order_id | id | N | FK purchase_order | Mandatory in v1 (D-15) |
| location_id | id | N | FK location | Composite FK with purchase_order_id to the PO's receiving location (BR-PRO-08) |
| status | code | N | | DRAFT, POSTED, REVERSED |
| received_by | id | N | FK app_user | |
| received_at | timestamp | N | | When goods physically arrived |
| delivery_note_number | text | Y | | Supplier's delivery note reference |
| posted_at | timestamp | Y | | When movements were created |
| notes | text | Y | | |

## goods_receipt_item
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| grn_item_id | id | N | PK | |
| goods_receipt_id | id | N | FK goods_receipt | |
| po_item_id | id | N | FK purchase_order_item | Product is reached through this link |
| batch_id | id | Y | FK batch | Required for batch-tracked products (BR-PRO-12) |
| quantity_received | qty | N | | Delivered; greater than zero |
| quantity_rejected | qty | N | | 0 to quantity_received (BR-PRO-11) |
| rejection_reason | text | Y | | Required when quantity_rejected is above zero |
| unit_cost | cost | N | | VAT-exclusive; defaults to the PO price; becomes the RECEIPT movement cost (BR-INV-13) |

Unique on (goods_receipt_id, po_item_id, batch_id) with NULLS NOT DISTINCT. Accepted quantity = received minus rejected (derived).

## supplier_invoice
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| supplier_invoice_id | id | N | PK | |
| supplier_id | id | N | FK supplier | |
| invoice_number | text | N | UK* supplier_id | Supplier's number (BR-PRO-13) |
| invoice_date | date | N | | |
| due_date | date | Y | | As printed, or invoice date plus payment terms |
| subtotal_amount | money | N | | VAT-exclusive total |
| tax_amount | money | N | | |
| total_amount | money | N | | CHECK equals subtotal plus tax |
| fiscal_reference | text | Y | | Supplier's eTIMS reference, for input VAT evidence (verify requirements, Phase 1 checklist) |
| status | code | N | | RECORDED, MATCHED, DISPUTED, CANCELLED |
| recorded_by | id | N | FK app_user | |
| recorded_at | timestamp | N | | |
| matched_at | timestamp | Y | | |
| notes | text | Y | | |

## supplier_invoice_receipt
Link between an invoice and the deliveries it bills.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| supplier_invoice_id | id | N | PK, FK supplier_invoice | |
| goods_receipt_id | id | N | PK, FK goods_receipt, UK | A GRN is billed at most once (BR-PRO-14) |
