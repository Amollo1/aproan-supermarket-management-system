# APROAN Supermarket Management System (ASMS)

> Centralized PostgreSQL database for a multi-branch Kenyan supermarket chain.
> **Fictional client.** All data in this repository is synthetic.

**Status:** Phase 2 (Data modelling) in progress: logical model modules 1 to 4A merged, module 4B in review. Phase 1 verification of Kenyan regulatory items is still open. See the [roadmap](#roadmap).

## Business problem
APROAN is a mini supermarket in Nairobi CBD planning to grow into a chain (central warehouse plus branches in Nairobi, Kisumu, Siaya, Mombasa and Nakuru). It needs one reliable source of truth for stock, sales, purchasing and customers that works across branches and tolerates unreliable internet.

## Quick start
```bash
cp .env.example .env          # then edit the password
docker compose up -d
docker compose exec db psql -U aproan_admin -d aproan -c "\dx"
```
Optional GUI: `docker compose --profile tools up -d` then open http://localhost:5050.
Reset everything: `docker compose down -v`.

## Repository layout
| Folder | Content |
|---|---|
| `01_business_requirements/` | Assumptions, BRD, process flows, business rules, NFRs |
| `02_conceptual_model/` | Conceptual ERD |
| `03_logical_model/` | Logical ERD, normalization notes, data dictionary |
| `04_physical_model/` | DBML, data types, indexes, naming conventions |
| `05_database/` | Init scripts and versioned migrations |
| `06_sample_data/` | Deterministic synthetic data generators |
| `07_testing/` | pgTAP and SQL tests |
| `08_analytics/` | Reporting views, SQL analytics, Power BI exports |
| `09_application/` | Thin FastAPI layer and offline-sync simulator |
| `10_documentation/` | Architecture, ADRs, Git workflow |

## Roadmap
| # | Phase | Tag | Status |
|---|---|---|---|
| 0 | Setup | `v0.0-setup` | Done |
| 1 | Requirements | `v0.1-requirements` | Drafted, verification open |
| 2 | Data modelling (conceptual, logical, normalization) | `v0.2-logical-model` | In progress (modules 1 to 4A done, 4B in review) |
| 3 | Physical design | `v0.3-physical-model` | |
| 4 | Implementation (migrations) | `v0.4-schema` | |
| 5 | Synthetic data | `v0.5-seed-data` | |
| 6 | Business logic, security, RLS | `v0.6-logic` | |
| 7 | Testing | `v0.7-tests` | |
| 8 | Performance and backup | `v0.8-performance` | |
| 9 | Analytics and Power BI | `v0.9-analytics` | |
| 10 | Thin API (optional) | `v0.10-api` | |
| 11 | Release | `v1.0.0` | |

## Key design decisions
See [`10_documentation/adr/`](10_documentation/adr/).

## Limitations
Synthetic data only. No real POS application. eTIMS integration is modelled as a status record, not implemented.
