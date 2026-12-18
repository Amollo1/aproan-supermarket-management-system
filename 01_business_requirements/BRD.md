# Business Requirements Document (BRD)
**Project:** APROAN Supermarket Management System (ASMS)
**Version:** 0.1 draft | **Author:** _Benard Onyango Omoga_ | **Date:** 2026-12-17
**Related:** [assumptions.md](assumptions.md), [business_rules.md](business_rules.md), [process_flows.md](process_flows.md)

## 1. Purpose
Define what the centralized database must do so APROAN can grow from one mini supermarket to a multi-country chain with consistent stock, sales and purchasing records.

## 2. Business background and problem
APROAN trades from one Nairobi CBD outlet. Expansion creates problems that a single-shop workflow cannot handle:
- No consolidated view of stock across locations
- Stock transfers between warehouse and branches are untracked
- Price and VAT changes are hard to audit historically
- Branch managers and head office need different data access
- Internet outages must not stop sales

## 3. Objectives and success measures
| # | Objective | Measure |
|---|---|---|
| O1 | Single source of truth for stock, sales and purchasing | Stock per location reconciles to movement ledger with zero variance |
| O2 | Support new branches without schema change | New branch = new rows only |
| O3 | Preserve history | Any past sale reproduces its price, tax and cashier exactly |
| O4 | Resilient selling | Offline sales sync with zero duplicates and zero loss |
| O5 | Controlled access | Branch users see only their branch's data |
| O6 | Decision support | Reporting views answer management questions (section 8) |

## 4. Scope
### 4.1 In scope (v1, built)
| Module | Capabilities |
|---|---|
| Administration | Counties, locations (branch/warehouse), users, roles, audit log |
| Catalogue | Products, categories, brands, units, barcodes, price history, tax classes |
| Inventory | Movement ledger, balances, batches and expiry, transfers, adjustments, reorder levels |
| Procurement | Suppliers, purchase orders, goods received notes, supplier invoices |
| Sales/POS | Sales, lines, payments (cash, M-Pesa, card), returns, shifts, till reconciliation |
| Customers | Customer record, consent flag, loyalty points (minimal) |
| Offline support | Idempotent sale ingestion, sync batches, inventory exceptions |
| Compliance | Fiscal document status record (eTIMS-ready) |
| Employees (minimal) | Employees, positions, location assignments |

### 4.2 Design only, not built (v2)
HR and payroll, finance and expenses, customer feedback and segmentation, online orders and delivery, promotions engine (basic discount fields only in v1).

### 4.3 Out of scope
Real POS application, hardware integration, live eTIMS or M-Pesa API connections, accounting general ledger.

## 5. Stakeholders
| Stakeholder | Interest | Typical access |
|---|---|---|
| Owner / Head office management | Network performance, profitability | All locations, read-mostly |
| Branch manager | Own branch operations, stock, staff | Own branch only |
| Cashier | Process sales and returns | Create sales, own shift |
| Stock/warehouse clerk | Receive, transfer, adjust stock | Own location |
| Procurement officer | Suppliers, POs | All locations' POs |
| Accountant | Supplier invoices, reconciliation | Read finance-related data |
| Auditor | Verify integrity | Read-only, including audit log |
| DBA / IT (Benard Omoga) | Maintain database | Admin |

## 6. Functional requirements
Priority: **M** = must, **S** = should, **C** = could.

### Administration
| ID | Requirement | P |
|---|---|---|
| FR-ADM-01 | Maintain counties and locations of type BRANCH or WAREHOUSE | M |
| FR-ADM-02 | Assign users to roles and to one or more locations | M |
| FR-ADM-03 | Record who changed sensitive data and when (audit log) | M |

### Catalogue
| ID | Requirement | P |
|---|---|---|
| FR-CAT-01 | Maintain products with category, brand, unit of measure and tax class | M |
| FR-CAT-02 | Support multiple barcodes per product | M |
| FR-CAT-03 | Keep price history with effective dates; no overlapping periods | M |
| FR-CAT-04 | Allow location-specific price overrides | S |
| FR-CAT-05 | Flag products as batch/expiry tracked | M |

### Inventory
| ID | Requirement | P |
|---|---|---|
| FR-INV-01 | Record every stock change as an immutable movement | M |
| FR-INV-02 | Maintain current balance per product, location and batch | M |
| FR-INV-03 | Support transfers with dispatched, in-transit and received states | M |
| FR-INV-04 | Support adjustments (damage, theft, count correction) with reason and approver | M |
| FR-INV-05 | Report stock below reorder level | M |
| FR-INV-06 | Dispatch batches in first-expiry-first-out (FEFO) order | S |
| FR-INV-07 | Report items near expiry | M |

### Procurement
| ID | Requirement | P |
|---|---|---|
| FR-PRO-01 | Maintain suppliers and supplier-product terms | M |
| FR-PRO-02 | Create purchase orders addressed to a receiving location | M |
| FR-PRO-03 | Record goods received against a PO, supporting partial deliveries | M |
| FR-PRO-04 | Record supplier invoices and match them to PO and GRN | S |
| FR-PRO-05 | Track supplier lead time and fill rate | S |

### Sales
| ID | Requirement | P |
|---|---|---|
| FR-SAL-01 | Record a sale with lines, price charged, tax and discount per line | M |
| FR-SAL-02 | Support split payments across methods | M |
| FR-SAL-03 | Process returns linked to the original sale | M |
| FR-SAL-04 | Void a sale through a reversing record, never deletion | M |
| FR-SAL-05 | Manage cashier shifts with opening float and closing reconciliation | M |
| FR-SAL-06 | Generate unique receipt numbers per location and terminal | M |
| FR-SAL-07 | Record fiscal document status per sale | M |

### Offline and sync
| ID | Requirement | P |
|---|---|---|
| FR-OFF-01 | Accept sales created offline using a client-generated unique key | M |
| FR-OFF-02 | Retried syncs must not create duplicates | M |
| FR-OFF-03 | Record occurrence time and receipt time separately | M |
| FR-OFF-04 | Accept completed sales even if stock goes negative; log an exception | M |
| FR-OFF-05 | Log every sync batch and its outcome | M |

### Customers
| ID | Requirement | P |
|---|---|---|
| FR-CUS-01 | Optional customer record with recorded consent | M |
| FR-CUS-02 | Earn and redeem loyalty points as ledger entries | S |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-01 | Integrity | Foreign keys, CHECK and UNIQUE constraints enforce rules in the database, not only the application |
| NFR-02 | Consistency | A sale, its payments and its stock movements commit atomically |
| NFR-03 | Concurrency | Two terminals selling the last unit cannot both succeed silently (documented behaviour) |
| NFR-04 | Performance | Point-of-sale lookups (barcode to price) under 50 ms at full seed volume; target to be validated in Phase 8 |
| NFR-05 | Availability | Branches keep selling during outages (offline design); database backed up daily with tested restore |
| NFR-06 | Security | Least-privilege roles; Row-Level Security by location; no shared accounts |
| NFR-07 | Privacy | Personal data minimised; consent recorded; retention rules documented (verify against DPA 2019) |
| NFR-08 | Auditability | Sensitive changes logged with user, time, old and new values |
| NFR-09 | Maintainability | Schema changes only via versioned migrations; naming conventions documented |
| NFR-10 | Reproducibility | `docker compose up` yields a working database; seed data is deterministic |
| NFR-11 | Scalability | Adding a branch needs no schema change; design supports ~10x assumed volume |
| NFR-12 | Time | All timestamps TIMESTAMPTZ; reports use Africa/Nairobi business dates |

## 8. Reporting requirements (drive Phase 9)
1. Daily sales by location, category, cashier and payment method
2. Stock valuation by location
3. Slow-moving and dead stock
4. Items below reorder level and near expiry
5. Gross margin by product and category
6. Supplier lead time and fill rate
7. Till reconciliation (expected vs counted cash)
8. Inter-location transfer ageing (in-transit too long)
9. Offline sync health and inventory exceptions

## 9. Constraints
- Solo developer; portfolio timeline
- PostgreSQL 16, open-source tooling only
- Synthetic data only

## 10. Risks
| Risk | Likelihood | Mitigation |
|---|---|---|
| Scope creep into HR/finance | High | Strict v1/v2 boundary; revisit only after v1.0.0 |
| Unverified Kenyan regulatory details | Medium | Phase 1 verification checklist; keep fiscal data flexible |
| Over-engineering (partitioning, RLS) | Medium | State plainly these demonstrate technique; benchmark honestly |
| Ledger and balance drift | Medium | Reconciliation test in Phase 7 |

## 11. Open questions
See the verification checklist in [assumptions.md](assumptions.md).

## 12. Glossary
| Term | Meaning |
|---|---|
| SKU | Stock-keeping unit; one sellable product variant |
| GRN | Goods received note |
| PO | Purchase order |
| FEFO | First-expiry-first-out |
| DSD | Direct store delivery (supplier to branch) |
| eTIMS | KRA electronic tax invoice management system |
| RLS | Row-Level Security (PostgreSQL feature) |
| Ledger | Append-only record of events; balances derive from it |
