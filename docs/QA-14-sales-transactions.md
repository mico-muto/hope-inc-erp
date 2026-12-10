# QA-14: Sales Transactions

**Scope:** Sales list, headers, details, totals, and transaction rights.
**Execution status:** Not run; use isolated synthetic customer/product/employee records.

| ID | Test | Expected result |
|---|---|---|
| SALE-01 | Open Sales with module access and no mutation rights. | Authorized transaction rows display without mutation controls. |
| SALE-02 | Create a sale with active customer and employee references. | A sale is created and appears in the list. |
| SALE-03 | Add a line for an active product with an effective price. | Quantity, as-of-sale-date unit price, and line total are correct. |
| SALE-04 | Attempt a line with an inactive product or no effective price. | Server rejects it with no partial detail row. |
| SALE-05 | Call sale/header/detail mutation RPCs without matching rights. | Each unauthorized request is rejected without changing totals. |

Verify calculations from stored test inputs, not merely the formatted display.
