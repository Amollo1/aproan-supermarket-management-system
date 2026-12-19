# Logical Model, Module 5: Customers and Loyalty
**Status:** Draft for review | **Related:** BRD FR-CUS; rules BR-CUS; ADR-0001, ADR-0008, ADR-0011, ADR-0012
**Depends on:** Module 1 (`location`, `app_user`), Module 4A (`sale`, `payment`, `payment_method`), Module 4B (`sale_return`, `return_refund`).

## 1. What this module does, and what it deliberately leaves out
Customers are **optional**: most sales are anonymous. A customer exists only to earn and spend loyalty points. Because customer data is personal data under the Data Protection Act, 2019 (to be verified in Phase 1), this module is designed around **consent, minimisation and anonymisation**.

| In v1 | Out of v1 (v2) |
|---|---|
| Customer with name, phone, optional email | Date of birth, national ID, address, gender (minimisation, D-36) |
| Consent recorded per purpose, with history | Online accounts, delivery addresses |
| Points earned on sales, spent as a payment, reversed on returns | Points expiry, tiers, coupons, campaigns |
| Customer segments as **derived views** | Stored segments and campaign tables |

### Worked example: a points ledger
Placeholder rule (assumption A-22): **1 point per KES 100 of eligible spend; 1 point is worth KES 1 when redeemed.** Customer "Achieng" (synthetic) is enrolled with loyalty consent.

| # | Event | txn_type | points | basis_amount | Source | Balance after |
|---|---|---|---|---|---|---|
| 1 | Sale of 2,340.00 | EARN | +23 | 2,340.00 | sale | 23 |
| 2 | Next sale of 1,500.00, pays 20 points as part of the payment | REDEEM | −20 | | payment (LOYALTY_POINTS, 20.00) | 3 |
| 3 | Same sale earns on the part not paid with points (1,500 − 20 = 1,480) | EARN | +14 | 1,480.00 | sale | 17 |
| 4 | She returns goods with 250.00 eligible refund | EARN_REVERSAL | −2 | 250.00 | return | 15 |

The balance is **never stored**: it is the sum of the points column, 23 − 20 + 14 − 2 = 15 (D-37). Every row records which rule applied and the amount it was based on, so "why did I get 14 points?" can always be answered.

### Why loyalty has no balance table, but stock does
ADR-0001 keeps a stored stock balance because a hot product row is read on every sale and a movement table holds millions of rows. A customer has a few hundred ledger rows at most, and one customer is read at a time, so summing them is fast. The simpler design wins: no second structure, no drift, and BR-CUS-02 is true by construction. The same reasoning applied differently gives a different answer, which is a good point to make in an interview.

## 2. Logical ERD
```mermaid
erDiagram
    customer ||--o{ customer_consent : gives
    customer |o--o{ sale : buys
    customer ||--o{ loyalty_transaction : accrues
    location |o--o{ customer : enrolled_at
    app_user |o--o{ customer : enrolled_by
    loyalty_rule |o--o{ loyalty_transaction : applied
    sale |o--o{ loyalty_transaction : earns
    payment |o--o{ loyalty_transaction : redeems
    sale_return |o--o{ loyalty_transaction : reverses_earn
    return_refund |o--o{ loyalty_transaction : restores

    customer {
        bigint customer_id PK
        string loyalty_number UK "printed on card"
        string first_name
        string last_name "nullable"
        string phone "nullable, E.164, UK where set"
        string email "nullable"
        string status "ACTIVE or ANONYMISED"
        timestamp registered_at
        bigint registered_location_id FK
        bigint registered_by FK "app_user"
        timestamp anonymised_at "nullable"
    }
    customer_consent {
        bigint consent_id PK
        bigint customer_id FK
        string purpose "LOYALTY_PROGRAMME, MARKETING_SMS, MARKETING_EMAIL"
        timestamp granted_at
        timestamp withdrawn_at "nullable"
        string capture_channel "IN_STORE_FORM or OTHER"
        bigint captured_by FK "app_user"
        string notice_version "privacy notice shown"
    }
    loyalty_rule {
        bigint loyalty_rule_id PK
        decimal earn_amount_per_point "spend needed per point"
        decimal redeem_value_per_point "KES value of one point"
        int min_redeem_points
        date effective_from
        date effective_to "nullable"
        bigint created_by FK "app_user"
    }
    loyalty_transaction {
        bigint loyalty_txn_id PK
        bigint customer_id FK
        string txn_type "EARN, REDEEM, EARN_REVERSAL, REDEEM_REVERSAL, ADJUSTMENT"
        int points "signed, never zero"
        timestamp occurred_at "business time"
        timestamp recorded_at "server time"
        bigint loyalty_rule_id FK "nullable, set for EARN and EARN_REVERSAL"
        decimal basis_amount "nullable, spend the points were based on"
        bigint sale_id FK "nullable, EARN"
        bigint payment_id FK "nullable, REDEEM"
        bigint return_id FK "nullable, EARN_REVERSAL"
        bigint return_refund_id FK "nullable, REDEEM_REVERSAL"
        bigint approved_by FK "nullable, ADJUSTMENT only"
        string reason_note "nullable, ADJUSTMENT only"
    }
    sale {
        bigint sale_id PK "Module 4A"
    }
    payment {
        bigint payment_id PK "Module 4A"
    }
    sale_return {
        bigint return_id PK "Module 4B"
    }
    return_refund {
        bigint return_refund_id PK "Module 4B"
    }
    location {
        bigint location_id PK "Module 1"
    }
    app_user {
        bigint user_id PK "Module 1"
    }
```

### Relationship reading guide
| Relationship | Cardinality | Notes |
|---|---|---|
| customer to customer_consent | 1 : many | One row per grant. Withdrawing sets `withdrawn_at`; granting again adds a new row, so history is kept |
| customer to sale | 0..1 : many | Anonymous sales are normal. The customer on a sale is fixed at posting (ADR-0008) |
| customer to loyalty_transaction | 1 : many | Append-only ledger |
| loyalty_transaction to source | each row has the source its type requires | EARN: sale; REDEEM: payment; EARN_REVERSAL: return; REDEEM_REVERSAL: return refund; ADJUSTMENT: none (BR-CUS-12) |
| loyalty_rule to loyalty_transaction | 0..1 : many | The rule in force when points were earned is recorded, so later rate changes never alter history |

Seed note: `payment_method` gains a fourth reference row, **LOYALTY_POINTS** (not cash, no reference needed). This is data, not a schema change to Module 4A.

## 3. Rules added or changed by this module
| ID | Rule | Enforcement |
|---|---|---|
| BR-CUS-01 | **Revised.** A customer is created together with an active LOYALTY_PROGRAMME consent; enrolment without it is impossible | PROC (single enrolment procedure) |
| BR-CUS-02 | **Clarified.** The loyalty balance is the sum of ledger points. There is no stored balance, so no drift is possible | View `v_loyalty_balance` |
| BR-CUS-03 | **Extended.** Phone numbers are E.164 and unique among customers that have one | DB (CHECK, partial unique) |
| BR-CUS-04 | At most one active consent per customer and purpose | DB (partial unique where `withdrawn_at` is null) |
| BR-CUS-05 | Consent rows are never deleted; withdrawal sets `withdrawn_at` | TRG / permissions |
| BR-CUS-06 | Marketing messages go only to customers with an active matching marketing consent | View `v_marketing_audience` |
| BR-CUS-07 | Points earned on a sale = floor(eligible amount / `earn_amount_per_point`), using the rule effective at the sale's `occurred_at`. Eligible amount = sale total minus the part paid with points. The rule and the basis are recorded | PROC |
| BR-CUS-08 | A redemption needs enough points (balance at least the points redeemed and at least `min_redeem_points`). The customer row is locked while checking and inserting, so two tills cannot spend the same points | PROC (FOR UPDATE) |
| BR-CUS-09 | Points spent on a sale are a payment row with method LOYALTY_POINTS, amount = points x `redeem_value_per_point`. It never enters the cash drawer | PROC |
| BR-CUS-10 | A return reverses earned points on the refunded eligible amount (EARN_REVERSAL, using the original rule), and restores points when a refund row uses LOYALTY_POINTS (REDEEM_REVERSAL). A reversal may leave the balance negative; redemption stays blocked until it is positive again | PROC |
| BR-CUS-11 | Ledger rows are never updated or deleted. A manual ADJUSTMENT needs `reason_note` and an `approved_by` different from the requester | TRG / permissions + CHECK |
| BR-CUS-12 | Type, sign and source must agree: EARN positive with `sale_id`; REDEEM negative with `payment_id`; EARN_REVERSAL negative with `return_id`; REDEEM_REVERSAL positive with `return_refund_id`; ADJUSTMENT either sign with no source | DB (CHECK) |
| BR-CUS-13 | Loyalty rule periods cannot overlap | DB (EXCLUDE) |
| BR-CUS-14 | A customer with no sale or ledger activity for N months (A-23), or who requests erasure, is **anonymised**: personal fields cleared, status ANONYMISED, consents withdrawn. Sales and ledger rows stay, because financial records must be kept. Anonymised customers cannot earn or redeem | PROC |
| BR-CUS-15 | No date of birth, national ID, address or gender is stored in v1 (data minimisation) | Design |
| BR-CUS-16 | A sale for a customer who was anonymised before an offline sync arrives is still accepted; no points are earned and the customer link stays | PROC |
| BR-CUS-17 | Redemption needs a live connection, because the central ledger is the only authority on balance. Earning works offline and is credited when the sale is ingested. If a points payment ever arrives from offline, the sale is accepted and the balance may go negative (reported in a view) | App rule + PROC |

### Assumptions added
| ID | Assumption |
|---|---|
| A-22 | Earn rate 1 point per KES 100 of eligible spend; redemption value KES 1 per point; minimum redemption 50 points (placeholders for a business decision) |
| A-23 | Inactive customers are anonymised after 24 months without activity (placeholder; verify retention duties under the Data Protection Act, 2019) |

## 4. Posting loyalty with a sale (built in Phase 6)
1. During the sale transaction, if a customer is attached and active, take the rule effective at `occurred_at`.
2. If points are being spent: lock the customer row, check the balance (BR-CUS-08), insert the `payment` (LOYALTY_POINTS) and the REDEEM row.
3. Insert the EARN row for the eligible amount (BR-CUS-07).
4. Commit with the rest of the sale. Any failure rolls back everything, including the points.

## 5. Derived views planned (Phase 4 and 9)
| View | Answers |
|---|---|
| `v_loyalty_balance` | Points per customer |
| `v_loyalty_liability` | Outstanding points x redemption value, the money the business owes in rewards |
| `v_customer_summary` | Visits, spend, average basket, last visit, by customer |
| `v_customer_rfm` | Recency, frequency and monetary scores and a segment label (segmentation is derived, never stored) |
| `v_marketing_audience` | Customers with active marketing consent, by channel |
| `v_retention_candidates` | Customers due for anonymisation under BR-CUS-14 |
| `v_loyalty_anomalies` | Negative balances and points payments that arrived offline |

## 6. Decisions needing your confirmation
| ID | Decision | Recommendation | Alternative |
|---|---|---|---|
| D-34 | Earn and redeem rates | A small **`loyalty_rule` table** with effective dates, so a rate change is data, not code | Constants inside procedures |
| D-35 | Consent | **A `customer_consent` table**, one row per grant, per purpose, with withdrawal date and notice version (ADR-0011) | A boolean column on the customer |
| D-36 | Customer data | **Name, phone, optional email only.** No date of birth, ID or address in v1 | Collect more now |
| D-37 | Points balance | **Derived by summing the ledger** (ADR-0012) | A maintained balance table like `stock_balance` |
| D-38 | Redemption | **A LOYALTY_POINTS payment method**, online only; earning works offline | Treat points as a discount; allow offline redemption |
| D-39 | Removing customers | **Anonymise, never delete**, so sales and ledger history survive | Hard delete with cascading history |

Counting note: the model now has **53 entities** (51 plus `customer_consent` and `loyalty_rule`). If you want to trim, `loyalty_rule` could become constants and `customer_consent` a boolean, but I recommend keeping both: consent history and configurable rates are exactly the kind of detail reviewers look for.
