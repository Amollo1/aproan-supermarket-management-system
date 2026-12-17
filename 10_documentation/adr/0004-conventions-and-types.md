# ADR-0004: Naming, keys, money and time conventions
- **Status:** Accepted
- **Date:** 2026-12-17

## Decision
| Topic | Convention | Reason |
|---|---|---|
| Naming | snake_case, singular table names (`product`, `sale_item`), `id` as primary key, FK as `<table>_id` | Consistency and readable joins |
| Primary keys | `BIGINT GENERATED ALWAYS AS IDENTITY` | Compact, fast joins; no client-supplied ids |
| External keys | UUID only where a client must generate identity (offline sales) | Idempotency without exposing internal ids |
| Money | `NUMERIC(12,2)`; never FLOAT | Exact arithmetic |
| Quantities | `NUMERIC(12,3)` | Weighed goods (kg) need fractions |
| Time | `TIMESTAMPTZ`; explicit `business_date` where reporting needs it | Correct across timezones and offline lag |
| Deletion | Soft delete (`is_active`) for master data; posted transactions never deleted | Audit and history |
| Schemas | Functional schemas, e.g. `admin`, `catalog`, `inventory`, `procurement`, `sales`, `crm`, `audit` | Clear boundaries and permissions (finalised in Phase 3) |

## Consequences
Conventions apply to every migration; reviewed in each phase's definition of done.
