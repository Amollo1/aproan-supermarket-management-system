# Normalization Notes
This file grows with each module. Normalization is applied to **functional dependencies**, so for each step we state what determines what.

---
## Module 1: Administration and Catalogue

### Starting point: the "spreadsheet" view
Imagine how APROAN keeps products today, one row per product:

| sku | name | category | parent_category | brand | unit | tax_class | tax_rate | barcodes | price_nbo | price_ksm | price_msa |
|---|---|---|---|---|---|---|---|---|---|---|---|
| FLR-001 | Exe Wheat Flour 2kg | Flour | Baking | Exe | PC | STANDARD | 16 | 6161100001, 6161100002 | 245 | 250 | 252 |

Problems: repeating values in one cell, repeating column groups per branch, facts about categories and taxes copied into every product row, and no price history. These cause the three classic anomalies: **update** (change a tax rate in 4,000 rows), **insert** (cannot record a tax class with no products) and **delete** (deleting the last product loses the category).

### First normal form (1NF): atomic values, no repeating groups
| Violation | Fix |
|---|---|
| `barcodes` holds several values in one cell | New table `product_barcode`, one row per barcode |
| `price_nbo`, `price_ksm`, `price_msa` are a repeating group, and a new branch would add a column | New table `product_price`, one row per product, location and period |

Adding a branch is now an INSERT, not an ALTER TABLE. That supports objective O2 in the BRD.

### Second normal form (2NF): no partial dependency on part of a key
Relevant where a key is composite. Take the natural key of price history: `(product_id, location_id, effective_from)`.
- `selling_price` depends on all three: correct.
- If we had stored `product_name` here, it would depend only on `product_id`: a partial dependency. It stays in `product`.

The same test applies to `employee_assignment` `(employee_id, location_id, start_date)`: `position_id` depends on the whole key, while employee name does not, so name stays in `employee`.

### Third normal form (3NF): no transitive dependency
| Dependency chain | Problem | Fix |
|---|---|---|
| `sku` to `tax_class` to `tax_rate` | Rate depends on the class, not the product | `tax_class` and `tax_rate` tables |
| `sku` to `category` to `parent_category` | Parent depends on the category | Self-reference in `category` |
| `sku` to `unit` to `allows_decimal` | Decimal permission is a property of the unit | `unit_of_measure` table |
| `location` to `county` | County facts depend on the county | `county` table |

`tax_rate` is separate from `tax_class` for a different reason: the rate **changes over time**, so it needs its own effective dates. Otherwise a VAT change would overwrite history.

### Boyce-Codd normal form (BCNF)
Check: is every determinant a candidate key?
- `location`: `location_id` and `location_code` are both candidate keys. Every other attribute depends on either. Passes.
- `tax_rate`: `(tax_class_id, effective_from)` is a candidate key and determines `rate_percent`. Passes.
- `product_barcode`: `barcode` determines everything and is unique. Passes.
- `user_role`, `user_location`: all-key tables. Pass.

### Fourth normal form (4NF): independent multi-valued facts
A user has roles and a user has locations, and these are independent facts. A single table `(user_id, role_id, location_id)` would force every role to be repeated for every location (cross-product redundancy) and a user with two roles and three locations would need six rows. Two separate link tables, `user_role` and `user_location`, avoid this.

A trade-off to state honestly: this means a role applies to *all* the user's locations. If APROAN later needs "manager at Kisumu, cashier at Nairobi", the dependency is no longer independent and the design must change to `(user_id, location_id, role_id)`. Recorded as a known limitation.

### What normalization cannot express
Rules such as "price periods must not overlap" are not functional dependencies. They are enforced with constraints (EXCLUDE using gist), recorded as BR-CAT-06 and BR-CAT-07.

### Deliberate denormalization in this module
None. A deliberate denormalization appears in Module 4: `sale_item` will copy the price, tax rate and tax amount from the catalogue. That is not redundancy to remove; it is a **historical snapshot** (the value at the moment of sale), which is what business rule BR-SAL-02 requires.

### Surrogate and natural keys
Each table has a surrogate `BIGINT` key (ADR-0004) and natural identifiers (`sku`, `barcode`, `location_code`, `username`) as UNIQUE constraints. Natural keys can change or be mistyped; surrogate keys keep foreign keys stable.
