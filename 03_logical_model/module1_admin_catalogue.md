# Logical Model, Module 1: Administration and Catalogue
**Status:** Decisions D-01 to D-06 confirmed (accept all recommendations), 2026-12-17 | **Related:** BRD FR-ADM, FR-CAT; rules BR-CAT, BR-SEC; ADR-0003, ADR-0004

## 1A. Administration
```mermaid
erDiagram
    county ||--o{ location : contains
    location ||--o{ terminal : hosts
    location ||--o{ employee_assignment : staffed_by
    employee ||--o{ employee_assignment : works_as
    position ||--o{ employee_assignment : defines
    employee |o--o| app_user : may_have
    app_user ||--o{ user_role : granted
    role ||--o{ user_role : assigned
    app_user ||--o{ user_location : may_access
    location ||--o{ user_location : accessible_by
    app_user |o--o{ audit_log : performs

    county {
        bigint county_id PK
        smallint county_code UK "official county number 1-47"
        string name UK
    }
    location {
        bigint location_id PK
        bigint county_id FK
        string location_code UK "e.g. NBO-CBD, NBO-WH"
        string name
        string location_type "BRANCH or WAREHOUSE"
        string address_line
        boolean is_active
        date opened_on
        date closed_on "nullable"
    }
    terminal {
        bigint terminal_id PK
        bigint location_id FK
        string terminal_code "UK with location_id"
        string description
        boolean is_active
    }
    role {
        bigint role_id PK
        string role_code UK "e.g. CASHIER, BRANCH_MANAGER"
        string name
        string description
    }
    app_user {
        bigint user_id PK
        bigint employee_id FK "nullable, UK"
        string username UK
        string email "nullable"
        boolean is_active
        timestamp created_at
        timestamp last_login_at "nullable"
    }
    user_role {
        bigint user_id PK, FK
        bigint role_id PK, FK
    }
    user_location {
        bigint user_id PK, FK
        bigint location_id PK, FK
    }
    employee {
        bigint employee_id PK
        string employee_number UK
        string first_name
        string last_name
        string phone "nullable, E.164"
        date hire_date
        date termination_date "nullable"
        boolean is_active
    }
    position {
        bigint position_id PK
        string title UK
        string description
    }
    employee_assignment {
        bigint assignment_id PK
        bigint employee_id FK
        bigint location_id FK
        bigint position_id FK
        date start_date
        date end_date "nullable"
    }
    audit_log {
        bigint audit_id PK
        timestamp occurred_at
        bigint user_id FK "nullable"
        string table_name
        string record_key
        string action "INSERT, UPDATE, DELETE"
        json old_values "nullable"
        json new_values "nullable"
    }
```

### Relationship reading guide (1A)
| Relationship | Cardinality | Optionality and notes |
|---|---|---|
| county to location | 1 : many | A location must belong to a county; a county may have no location yet |
| location to terminal | 1 : many | Terminals exist only at BRANCH locations (rule BR-LOC-01) |
| employee to app_user | 1 : 0..1 | Not every employee needs a login; not every user is an employee (e.g. external auditor) |
| app_user to role | many : many via `user_role` | A user may hold several roles |
| app_user to location | many : many via `user_location` | Drives Row-Level Security (BR-SEC-01). Head-office roles bypass the check |
| employee to location | many : many via `employee_assignment` | Assignment carries position and dates, so history is kept |
| audit_log to app_user | many : 0..1 | user is null for system actions |

`audit_log.record_key` is deliberately not a foreign key: it must survive deletion of the audited row and covers many tables.

## 1B. Catalogue
```mermaid
erDiagram
    category ||--o{ category : parent_of
    category ||--o{ product : classifies
    brand |o--o{ product : makes
    unit_of_measure ||--o{ product : measures
    tax_class ||--o{ product : taxes
    tax_class ||--o{ tax_rate : rated_by
    product ||--o{ product_barcode : identified_by
    product ||--o{ product_price : priced_by
    location |o--o{ product_price : overrides_for
    price_list_version ||--o{ product_price : introduced_in

    category {
        bigint category_id PK
        bigint parent_category_id FK "nullable"
        string name "UK with parent"
        string default_supply_route "WAREHOUSE or DIRECT"
        boolean is_active
    }
    brand {
        bigint brand_id PK
        string name UK
        boolean is_active
    }
    unit_of_measure {
        bigint uom_id PK
        string uom_code UK "PC, KG, L, PACK"
        string name
        boolean allows_decimal
    }
    tax_class {
        bigint tax_class_id PK
        string tax_class_code UK "STANDARD, ZERO_RATED, EXEMPT"
        string name
    }
    tax_rate {
        bigint tax_rate_id PK
        bigint tax_class_id FK
        decimal rate_percent
        date effective_from
        date effective_to "nullable"
    }
    product {
        bigint product_id PK
        string sku UK
        string name
        string description "nullable"
        bigint category_id FK
        bigint brand_id FK "nullable"
        bigint uom_id FK
        bigint tax_class_id FK
        boolean is_batch_tracked
        boolean is_active
        timestamp created_at
    }
    product_barcode {
        bigint barcode_id PK
        bigint product_id FK
        string barcode UK
        boolean is_primary
    }
    price_list_version {
        bigint price_list_version_id PK
        int version_number UK
        timestamp published_at
        bigint published_by FK "app_user"
        string notes "nullable"
    }
    product_price {
        bigint product_price_id PK
        bigint product_id FK
        bigint location_id FK "nullable: null = chain-wide"
        decimal selling_price "VAT-inclusive, A-14"
        date effective_from
        date effective_to "nullable"
        bigint price_list_version_id FK
        bigint created_by FK "app_user"
    }
```

### Relationship reading guide (1B)
| Relationship | Cardinality | Optionality and notes |
|---|---|---|
| category to category | 1 : many (self) | Root categories have no parent. Depth limited to 3 by convention |
| category to product | 1 : many | Every product has exactly one category |
| brand to product | 0..1 : many | Loose produce may have no brand |
| tax_class to tax_rate | 1 : many | Rates change over time; one active rate per class per date (BR-CAT-06) |
| product to product_barcode | 1 : many | A barcode maps to exactly one product (BR-CAT-02) |
| product to product_price | 1 : many | Price history; a location-specific row overrides the chain-wide row |
| price_list_version to product_price | 1 : many | A terminal holding version N has every price introduced in versions up to N |

## 2. Rules added or clarified by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-LOC-01 | Terminals, shifts and sales are only permitted at locations of type BRANCH | DB / PROC |
| BR-LOC-02 | A location code is never reused, even after closure | DB (UNIQUE) |
| BR-CAT-06 | Tax rates for the same class cannot overlap in time | DB (EXCLUDE) |
| BR-CAT-07 | Chain-wide and location-specific prices each cannot overlap per product | DB (EXCLUDE, two constraints, because NULL location needs separate handling) |
| BR-CAT-08 | Exactly one barcode per product is marked primary | DB (partial unique index) |
| BR-CAT-09 | A category cannot be its own ancestor | TRG / PROC |
| BR-ADM-01 | An employee has at most one assignment active on any date for the same location | DB (EXCLUDE) |
| BR-ADM-02 | A user cannot be assigned to an inactive location | PROC |

## 3. Design decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-01 | Credentials: store passwords in `app_user`? | **No.** Authentication belongs to the application or identity provider; the database stores identity and authorisation only. Revisit in Phase 6 with PostgreSQL roles for RLS | Store a password hash |
| D-02 | Employee personal data | Keep minimal (name, phone, dates). **No national ID or KRA PIN in v1**, supporting data minimisation under the Data Protection Act | Add when payroll arrives in v2 |
| D-03 | Location-specific prices | Same `product_price` table with nullable `location_id` | Separate `location_price` table |
| D-04 | Product variants and pack sizes | **One product = one SKU.** A 500 g and a 1 kg pack are separate products. No conversion factors in v1 | Add `product_pack` table later |
| D-05 | Cost price | Not on `product`. Cost comes from receipts (batch or movement cost), decided in Module 2 | Store a standard cost on product |
| D-06 | Selling price tax basis | VAT-inclusive (assumption A-14). Tax per line is derived and stored at sale time | VAT-exclusive pricing |
