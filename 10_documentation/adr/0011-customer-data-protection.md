# ADR-0011: Consent history, minimisation and anonymisation for customer data
- **Status:** Accepted
- **Date:** 2026-12-19

## Context
Customer name, phone and email are personal data. The Data Protection Act, 2019 (to be verified in Phase 1) expects a lawful basis such as consent, collection limited to what is needed, and the ability to stop processing. Financial records, however, must be kept.

## Options considered
1. **Boolean consent on the customer.** Simple, but it cannot show when consent was given or withdrawn, for what purpose, or under which privacy notice.
2. **A consent table, one row per grant and purpose.** Shows the full history and supports separate marketing choices.
3. **Hard-delete customers on request.** Cleanest for privacy, but destroys sales and ledger history or breaks foreign keys.

## Decision
- **Consent table** (option 2): purpose, granted and withdrawn timestamps, capture channel, staff member and privacy notice version. Rows are never deleted; withdrawal sets a date; a new grant is a new row. One active consent per customer and purpose is enforced by a partial unique index.
- **Minimisation:** only name, phone and optional email are stored. No date of birth, ID number, address or gender in v1. The M-Pesa payer phone number is not stored either (D-25).
- **Anonymise, never delete:** personal fields are cleared and the status becomes ANONYMISED. The `customer_id` stays, so sales, points history and reports keep working without identifying anyone. This runs after a retention period without activity (A-23) and on an erasure request.
- Marketing audiences come only from a view that requires active marketing consent.

## Consequences
- The model can answer "who consented to what, when, and under which notice?".
- Reports on past sales remain accurate after anonymisation.
- The retention period and exact legal duties are placeholders until the Phase 1 verification is done; the design does not depend on the final numbers.
- This is design support for compliance, not legal advice.
