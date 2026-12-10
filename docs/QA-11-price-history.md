# QA-11: Effective-Dated Price History

**Scope:** Price history, as-of-date lookups, and price mutation rights.
**Execution status:** Not run; use test products and dated prices.

| ID | Test | Expected result |
|---|---|---|
| PRICE-01 | Add two prices for different effective dates. | Both history rows are retained and sorted by effective date. |
| PRICE-02 | Request the price before the first effective date. | No price is returned for that date. |
| PRICE-03 | Request the price on and after each effective date. | The latest effective price on or before the requested date is returned. |
| PRICE-04 | Soft-delete the latest price and repeat the lookup. | Lookup falls back to the latest remaining active price. |
| PRICE-05 | Attempt Add/Edit/Delete price operations without each matching right. | Server rejects each operation and preserves history. |

Include a boundary check on the exact effective date; avoid comparing display formatting alone.
