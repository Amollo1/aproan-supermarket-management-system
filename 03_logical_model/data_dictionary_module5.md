# Data Dictionary, Module 5: Customers and Loyalty

**Domains:** as before (`id`, `code`, `text`, `money` = NUMERIC(12,2), `int`, `bool`, `date`, `timestamp`).
**Null?** N = required, Y = optional. **Key:** PK, FK, UK, UK* = unique together with the listed columns. `loyalty_transaction` is append-only (BR-CUS-11). All customer fields are personal data.

## customer
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| customer_id | id | N | PK | Stays after anonymisation so history keeps working |
| loyalty_number | code | N | UK | Number printed or scanned from the loyalty card; pseudonymous |
| first_name | text | N | | Replaced by a placeholder on anonymisation |
| last_name | text | Y | | Cleared on anonymisation |
| phone | text | Y | UK where set | E.164 (BR-CUS-03); cleared on anonymisation |
| email | text | Y | | Cleared on anonymisation |
| status | code | N | | ACTIVE or ANONYMISED |
| registered_at | timestamp | N | | |
| registered_location_id | id | N | FK location | Branch where the customer enrolled |
| registered_by | id | N | FK app_user | Staff member who enrolled them |
| anonymised_at | timestamp | Y | | Set with status ANONYMISED (BR-CUS-14) |

Last activity is **derived** from sales and the ledger, not stored.

## customer_consent
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| consent_id | id | N | PK | |
| customer_id | id | N | FK customer | |
| purpose | code | N | | LOYALTY_PROGRAMME, MARKETING_SMS, MARKETING_EMAIL |
| granted_at | timestamp | N | | |
| withdrawn_at | timestamp | Y | | Null while the consent is active; must be after granted_at |
| capture_channel | code | N | | IN_STORE_FORM or OTHER |
| captured_by | id | N | FK app_user | |
| notice_version | text | N | | Version of the privacy notice the customer saw |

Partial unique index: one row per customer and purpose where `withdrawn_at` is null (BR-CUS-04).

## loyalty_rule
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| loyalty_rule_id | id | N | PK | |
| earn_amount_per_point | money | N | | Eligible spend needed for one point; greater than zero (A-22) |
| redeem_value_per_point | money | N | | KES value of one point when redeemed; greater than zero |
| min_redeem_points | int | N | | Smallest redemption allowed; zero or more |
| effective_from | date | N | | |
| effective_to | date | Y | | No overlap (BR-CUS-13) |
| created_by | id | N | FK app_user | |

## loyalty_transaction
The points ledger.
| Column | Domain | Null? | Key | Description |
|---|---|---|---|---|
| loyalty_txn_id | id | N | PK | |
| customer_id | id | N | FK customer | |
| txn_type | code | N | | EARN, REDEEM, EARN_REVERSAL, REDEEM_REVERSAL, ADJUSTMENT |
| points | int | N | | Signed, never zero; sign matches type (BR-CUS-12) |
| occurred_at | timestamp | N | | Business time (for example the sale's `occurred_at`) |
| recorded_at | timestamp | N | | Server time |
| loyalty_rule_id | id | Y | FK loyalty_rule | Set for EARN and EARN_REVERSAL |
| basis_amount | money | Y | | Eligible spend the points were computed from |
| sale_id | id | Y | FK sale | Source of EARN |
| payment_id | id | Y | FK payment | Source of REDEEM (the LOYALTY_POINTS payment) |
| return_id | id | Y | FK sale_return | Source of EARN_REVERSAL |
| return_refund_id | id | Y | FK return_refund | Source of REDEEM_REVERSAL |
| approved_by | id | Y | FK app_user | ADJUSTMENT only; differs from the requester |
| reason_note | text | Y | | ADJUSTMENT only; required there |

CHECK: exactly the source column required by the type is set, and none for ADJUSTMENT (BR-CUS-12).
