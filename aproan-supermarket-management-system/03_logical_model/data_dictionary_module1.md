# Data Dictionary, Module 1: Administration and Catalogue

**Domains:** `id` = BIGINT identity or FK to one; `code` = short uppercase text; `text`; `money` = NUMERIC(12,2); `pct` = NUMERIC(5,2); `bool`; `date`; `timestamp` = TIMESTAMPTZ; `json` = JSONB.
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed column.

## county
Official Kenyan county. Reference data.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| county_id | id | N | PK | Surrogate key |
| county_code | smallint | N | UK | Official county number, 1 to 47 (CHECK) |
| name | text | N | UK | County name, e.g. Nairobi, Kisumu |

## location
A place where stock is held: a branch or the warehouse (ADR-0003).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| location_id | id | N | PK | Surrogate key |
| county_id | id | N | FK county | County where located |
| location_code | code | N | UK | Business code, e.g. NBO-CBD, NBO-WH. Never reused (BR-LOC-02) |
| name | text | N | | Display name |
| location_type | code | N | | BRANCH or WAREHOUSE (CHECK) |
| address_line | text | Y | | Street or building description |
| is_active | bool | N | | False after closure |
| opened_on | date | N | | Opening date |
| closed_on | date | Y | | Must be after opened_on if set |

## terminal
A till or POS device at a branch.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| terminal_id | id | N | PK | Surrogate key |
| location_id | id | N | FK location | Must be a BRANCH (BR-LOC-01) |
| terminal_code | code | N | UK* location_id | e.g. T01 |
| description | text | Y | | e.g. "Front till 1" |
| is_active | bool | N | | |

## role
Authorisation role (examples: CASHIER, BRANCH_MANAGER, STOCK_CLERK, PROCUREMENT_OFFICER, ACCOUNTANT, AUDITOR, HEAD_OFFICE, DBA).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| role_id | id | N | PK | |
| role_code | code | N | UK | |
| name | text | N | | |
| description | text | Y | | What the role may do |

## app_user
A system account. Holds identity and status only; no credentials (decision D-01).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| user_id | id | N | PK | |
| employee_id | id | Y | FK employee, UK | Linked employee if any; one account per employee |
| username | text | N | UK | Lowercase login name |
| email | text | Y | | Personal data |
| is_active | bool | N | | |
| created_at | timestamp | N | | |
| last_login_at | timestamp | Y | | |

## user_role
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| user_id | id | N | PK, FK app_user | |
| role_id | id | N | PK, FK role | |

## user_location
Locations a user may work in. Drives Row-Level Security (BR-SEC-01).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| user_id | id | N | PK, FK app_user | |
| location_id | id | N | PK, FK location | Must be active (BR-ADM-02) |

## employee
Minimal HR record (decision D-02). Personal data under the Data Protection Act, 2019.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| employee_id | id | N | PK | |
| employee_number | code | N | UK | Staff number |
| first_name | text | N | | |
| last_name | text | N | | |
| phone | text | Y | | E.164 format, e.g. +2547XXXXXXXX (BR-CUS-03 style CHECK) |
| hire_date | date | N | | |
| termination_date | date | Y | | Must be on or after hire_date |
| is_active | bool | N | | |

## position
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| position_id | id | N | PK | |
| title | text | N | UK | e.g. Cashier, Store Clerk, Branch Manager |
| description | text | Y | | |

## employee_assignment
Which employee works where, in which position, and when.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| assignment_id | id | N | PK | |
| employee_id | id | N | FK employee | |
| location_id | id | N | FK location | |
| position_id | id | N | FK position | |
| start_date | date | N | | |
| end_date | date | Y | | Null = current. No overlap per employee and location (BR-ADM-01) |

## audit_log
Append-only record of sensitive changes (BR-SEC-04). Lives in the `audit` schema.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| audit_id | id | N | PK | |
| occurred_at | timestamp | N | | Server time |
| user_id | id | Y | FK app_user | Null for system actions |
| table_name | text | N | | Audited table |
| record_key | text | N | | Primary key value of the changed row; not an FK by design |
| action | code | N | | INSERT, UPDATE or DELETE |
| old_values | json | Y | | Before image |
| new_values | json | Y | | After image |

## category
Hierarchical product classification.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| category_id | id | N | PK | |
| parent_category_id | id | Y | FK category | Null for top level (BR-CAT-09 prevents cycles) |
| name | text | N | UK* parent_category_id | e.g. Beverages, Fresh Produce |
| default_supply_route | code | N | | WAREHOUSE or DIRECT; supports BR-PRO-04 |
| is_active | bool | N | | |

## brand
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| brand_id | id | N | PK | |
| name | text | N | UK | |
| is_active | bool | N | | |

## unit_of_measure
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| uom_id | id | N | PK | |
| uom_code | code | N | UK | PC, KG, G, L, ML, PACK |
| name | text | N | | |
| allows_decimal | bool | N | | True for weighed or measured goods (KG, L) |

## tax_class
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| tax_class_id | id | N | PK | |
| tax_class_code | code | N | UK | STANDARD, ZERO_RATED, EXEMPT (verify classifications, Phase 1 checklist) |
| name | text | N | | |

## tax_rate
Rate history per tax class.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| tax_rate_id | id | N | PK | |
| tax_class_id | id | N | FK tax_class | |
| rate_percent | pct | N | | 0 to 100 (CHECK). Value to be verified against current KRA/VAT sources |
| effective_from | date | N | | |
| effective_to | date | Y | | Null = open-ended. No overlap per class (BR-CAT-06) |

## product
One sellable SKU (decision D-04).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| product_id | id | N | PK | |
| sku | code | N | UK | Internal stock code |
| name | text | N | | Shelf-label name |
| description | text | Y | | |
| category_id | id | N | FK category | |
| brand_id | id | Y | FK brand | |
| uom_id | id | N | FK unit_of_measure | |
| tax_class_id | id | N | FK tax_class | |
| is_batch_tracked | bool | N | | If true, receipts need batch and expiry (BR-INV-06) |
| is_active | bool | N | | Deactivate, never delete (BR-CAT-05) |
| created_at | timestamp | N | | |

## product_barcode
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| barcode_id | id | N | PK | |
| product_id | id | N | FK product | |
| barcode | text | N | UK | EAN-13, EAN-8, UPC or internal code |
| is_primary | bool | N | | Exactly one primary per product (BR-CAT-08) |

## price_list_version
A numbered publication of prices; terminals record which version they held (ADR-0002).
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| price_list_version_id | id | N | PK | |
| version_number | int | N | UK | Increasing |
| published_at | timestamp | N | | |
| published_by | id | N | FK app_user | |
| notes | text | Y | | Reason for the change |

## product_price
Selling price history.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| product_price_id | id | N | PK | |
| product_id | id | N | FK product | |
| location_id | id | Y | FK location | Null = chain-wide; value = location override (D-03) |
| selling_price | money | N | | VAT-inclusive; CHECK >= 0 (BR-CAT-04) |
| effective_from | date | N | | |
| effective_to | date | Y | | No overlap per product and scope (BR-CAT-07) |
| price_list_version_id | id | N | FK price_list_version | Version that introduced this price |
| created_by | id | N | FK app_user | |
