# Conceptual ERD (whole v1 system)

The conceptual model shows **entities and relationships only**: no attributes, keys or data types. Its purpose is to agree on *what the business cares about* before deciding how to store it. Attributes arrive in the logical model (`03_logical_model/`).

Link tables (many-to-many resolvers) are shown as direct many-to-many relationships here and become tables in the logical model.

## Big picture
```mermaid
erDiagram
    COUNTY ||--o{ LOCATION : contains
    LOCATION ||--o{ TERMINAL : hosts
    EMPLOYEE ||--o{ EMPLOYEE_ASSIGNMENT : works_as
    LOCATION ||--o{ EMPLOYEE_ASSIGNMENT : staffed_by
    EMPLOYEE |o--o| APP_USER : may_have
    APP_USER }o--o{ ROLE : granted
    APP_USER }o--o{ LOCATION : may_access

    CATEGORY ||--o{ PRODUCT : classifies
    BRAND |o--o{ PRODUCT : makes
    UNIT_OF_MEASURE ||--o{ PRODUCT : measures
    TAX_CLASS ||--o{ PRODUCT : taxes
    PRODUCT ||--o{ PRODUCT_BARCODE : identified_by
    PRODUCT ||--o{ PRODUCT_PRICE : priced_by

    PRODUCT ||--o{ BATCH : tracked_in
    PRODUCT ||--o{ STOCK_MOVEMENT : moves
    LOCATION ||--o{ STOCK_MOVEMENT : at
    LOCATION ||--o{ STOCK_BALANCE : holds
    PRODUCT ||--o{ STOCK_BALANCE : counted_in
    LOCATION ||--o{ STOCK_TRANSFER : sends
    LOCATION ||--o{ STOCK_TRANSFER : receives
    STOCK_TRANSFER ||--|{ STOCK_TRANSFER_ITEM : lists

    SUPPLIER ||--o{ PURCHASE_ORDER : receives
    LOCATION ||--o{ PURCHASE_ORDER : delivered_to
    PURCHASE_ORDER ||--|{ PURCHASE_ORDER_ITEM : lists
    PURCHASE_ORDER ||--o{ GOODS_RECEIPT : fulfilled_by
    GOODS_RECEIPT ||--|{ GOODS_RECEIPT_ITEM : lists
    SUPPLIER ||--o{ SUPPLIER_INVOICE : issues
    SUPPLIER_INVOICE }o--o{ GOODS_RECEIPT : covers

    TERMINAL ||--o{ SHIFT : runs
    SHIFT ||--o{ SALE : contains
    SALE ||--|{ SALE_ITEM : lists
    PRODUCT ||--o{ SALE_ITEM : sold_as
    SALE ||--|{ PAYMENT : settled_by
    PAYMENT_METHOD ||--o{ PAYMENT : type_of
    SALE ||--o{ SALE_RETURN : reversed_by
    SALE_RETURN ||--|{ SALE_RETURN_ITEM : lists
    SALE_RETURN ||--|{ RETURN_REFUND : refunded_by
    SALE_RETURN ||--o| FISCAL_DOCUMENT : credited_by
    SALE ||--o| FISCAL_DOCUMENT : documented_by
    SYNC_BATCH |o--o{ SALE : delivered_in
    SYNC_BATCH ||--|{ SYNC_BATCH_ITEM : contains
    CUSTOMER |o--o{ SALE : buys
    CUSTOMER ||--o{ LOYALTY_TRANSACTION : earns
    CUSTOMER ||--o{ CUSTOMER_CONSENT : gives
    LOYALTY_RULE |o--o{ LOYALTY_TRANSACTION : applied
```

*Updated 2026-12-18: Module 4B added `return_refund` and `sync_batch_item` (51 entities). Updated 2026-12-19: Module 5 added `customer_consent` and `loyalty_rule` (53 entities).*

## Entity inventory
| Module | Entities | Count |
|---|---|---|
| Administration | county, location, terminal, role, app_user, user_role, user_location, employee, position, employee_assignment, audit_log | 11 |
| Catalogue | category, brand, unit_of_measure, tax_class, tax_rate, product, product_barcode, price_list_version, product_price | 9 |
| Inventory | batch, stock_movement, stock_balance, stock_transfer, stock_transfer_item, stock_adjustment, stock_adjustment_item, adjustment_reason, reorder_level, inventory_exception | 10 |
| Procurement | supplier, supplier_product, purchase_order, purchase_order_item, goods_receipt, goods_receipt_item, supplier_invoice, supplier_invoice_receipt | 8 |
| Sales | shift, sale, sale_item, payment_method, payment, sale_return, sale_return_item, return_refund, fiscal_document, sync_batch, sync_batch_item | 11 |
| Customers | customer, customer_consent, loyalty_rule, loyalty_transaction | 4 |
| **Total** | | **53** |

Many of these are small lookup or link tables. Priority cut list if time runs short is in the Phase 2 notes in `03_logical_model/README.md`.

## Relationships needing a decision (handled in later modules)
| Topic | Question | Module |
|---|---|---|
| Stock movement source documents | A movement can come from a sale, GRN, transfer, adjustment or return. Use nullable FKs per document type, or a polymorphic reference? | 2 |
| Cost price | Where does cost live for margin reports (batch cost, moving average)? | 2 |
| Transfer in transit | Is "in transit" a pseudo-location or derived from transfer status? | 2 |
| Cashier identity | Cashier is an app_user or an employee? | 4 |
