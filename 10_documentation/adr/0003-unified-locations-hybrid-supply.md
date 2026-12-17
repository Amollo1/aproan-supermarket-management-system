# ADR-0003: One `locations` table and a hybrid supply model
- **Status:** Accepted
- **Date:** 2026-12-17

## Context
APROAN will have a central warehouse and several branches. Packaged goods are best bought centrally; fresh goods should go straight to branches to avoid spoilage.

## Options considered
1. Separate `warehouses` and `branches` tables with parallel stock structures. Duplicates logic.
2. **One `locations` table** with `location_type` (WAREHOUSE or BRANCH).

## Decision
Option 2. Purchase orders and GRNs target a location; stock movements and balances are per location; transfers move stock between two locations. Both supply flows (supplier to warehouse to branch, and supplier to branch) use the same tables.

## Consequences
- Selling is only permitted at BRANCH locations (CHECK or procedure rule).
- Fewer tables and one code path for stock logic.
- Adding a branch or a second warehouse requires only new rows.
