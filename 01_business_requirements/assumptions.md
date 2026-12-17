# Assumptions Log

APROAN is a **fictional client**. Because there is no stakeholder interview, these assumptions act as the requirements baseline. Each is numbered so the BRD, ADRs and tests can reference it. Change an assumption here first, then update dependants.

| ID | Assumption | Status | Impact if wrong |
|---|---|---|---|
| A-01 | Today: one mini supermarket in Nairobi CBD | Fixed | None |
| A-02 | 3-year target: 1 central warehouse (Nairobi) + 5 branches (Nairobi CBD, Kisumu, Siaya, Mombasa, Nakuru) | Assumed | Branch-specific seed data |
| A-03 | ~6,000 active SKUs; each branch stocks 3,000 to 5,000 | Assumed | Index and storage sizing |
| A-04 | ~800 sales/day at CBD, 300 to 500 at other branches, ~2,500 network-wide | Assumed | Partitioning justification |
| A-05 | Average basket is 6 lines | Assumed | Row volume estimates |
| A-06 | Annual volume: ~900K sales, ~5.5M sale lines, ~8M stock movements | Derived | Performance test size |
| A-07 | Payment mix: ~50% cash, ~40% M-Pesa, ~10% card | Assumed | Reconciliation design |
| A-08 | ~150 staff accounts, ~30 terminals | Assumed | Role and RLS design |
| A-09 | **Hybrid supply model**: packaged goods via central warehouse, fresh goods delivered directly to branches | Decision (ADR-0003) | Procurement and transfer model |
| A-10 | **Offline-capable POS** is a design requirement; no POS exists yet; v1 delivers the database support and a simulator, not a POS app | Decision (ADR-0002) | Sync and idempotency design |
| A-11 | v1 is **in-store sales only**; online orders and delivery are v2 | Decision | Scope |
| A-12 | Currency is KES, stored as NUMERIC(12,2) | Fixed | None |
| A-13 | All timestamps stored as TIMESTAMPTZ; business timezone is Africa/Nairobi (UTC+3, no DST) | Fixed | Reporting dates |
| A-14 | Prices are VAT-inclusive at the shelf; VAT is derived and stored per sale line | Assumed, **verify** | Tax calculation |
| A-15 | A single legal entity owns all branches | Assumed | No multi-company model |
| A-16 | Payroll, expenses, feedback and segmentation are v2 | Decision | Scope |
| A-17 | Only synthetic data is committed to the repository | Fixed | Data protection |

## Items to verify against current sources (Phase 1 task)
These change over time and must not be assumed from memory.

- [ ] KRA eTIMS: current invoice fields, offline behaviour, submission rules
- [ ] VAT: current standard rate and zero-rated/exempt classifications for supermarket goods
- [ ] Data Protection Act, 2019: retention and consent obligations for customer and employee data
- [ ] M-Pesa: transaction reference formats and what must be stored
