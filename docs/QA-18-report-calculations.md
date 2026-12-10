# QA-18: Report Filters and Calculations

**Scope:** Top reports, dates, ranking, and price-as-of-sale calculations.
**Execution status:** Not run; use known synthetic transactions.

| ID | Test | Expected result |
|---|---|---|
| CALC-01 | Run Top Customers with no date range. | Results rank descending by calculated sales amount. |
| CALC-02 | Run Top Products for a bounded date range. | Only qualifying sales dates contribute to quantity and amount. |
| CALC-03 | Run Top Sales with equal totals and a Top-N limit. | Tie ordering is deterministic and result count does not exceed N. |
| CALC-04 | Use From date after To date and invalid Top-N values. | Validation rejects each invalid filter. |
| CALC-05 | Change product price after a test sale and rerun reports. | Historical sales continue using the price effective on each sale date. |

Use hand-calculated expected totals and include rounding/boundary dates in the fixture.
