# ADR-0005: Moving weighted average cost per balance row
- **Status:** Accepted
- **Date:** 2026-12-17

## Context
Margin, stock valuation and cost of goods sold need a cost for each unit sold or held. Prices from suppliers change between deliveries. Decision D-05 deferred this to inventory design.

## Options considered
1. **Standard cost on `product`.** Simple, but ignores actual purchase prices and hides price variances.
2. **FIFO cost layers.** Accurate per unit, but needs a layer table, consumption tracking and complex returns and transfers.
3. **Moving weighted average**, maintained on each `stock_balance` row. One number per row, updated on inbound movements.

## Decision
Option 3. Each balance row (product, location, batch) keeps `avg_unit_cost`. Inbound movements recompute it (BR-INV-13); outbound movements record the current average as their `unit_cost` and leave it unchanged. Transfers carry the source average to the destination so cost follows the goods. Sales copy the movement cost onto the sale line when posted (Module 4), enabling margin reports without recomputation.

For batch-tracked products the batch has its own balance row, so cost is effectively specific to the lot.

## Consequences
- Valuation and margin are one join away, with no layer table.
- Costs use `NUMERIC(14,4)`, an addition to the ADR-0004 money convention, to limit rounding drift.
- Revaluation after back-dated corrections is not supported in v1; corrections are reversals at the recorded cost.
- The accounting policy must be confirmed by a real accountant before use in production. Weighted average and FIFO are generally accepted inventory valuation methods; the project documents the choice, not tax advice.
