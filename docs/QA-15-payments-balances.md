# QA-15: Payments and Outstanding Balances

**Scope:** Payment recording, validation, and computed balances.
**Execution status:** Not run; use synthetic sales and payment receipts.

| ID | Test | Expected result |
|---|---|---|
| PAY-01 | Record a positive payment against an active sale. | Payment is linked to the sale and balance decreases by its amount. |
| PAY-02 | Record a zero, negative, or over-balance payment. | Server rejects it; no payment is recorded. |
| PAY-03 | Record multiple valid payments. | Paid total and remaining balance equal the sum of valid payments. |
| PAY-04 | Attempt payment entry without the required Sales action right. | Server rejects the RPC with no receipt row. |
| PAY-05 | Refresh and reopen the sale after payment. | Payment history and balance remain consistent. |

Use a test receipt number and verify that retries do not duplicate a payment.
