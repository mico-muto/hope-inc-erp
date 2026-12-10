# QA-09: Customer CRUD

**Scope:** Customer listing, validation, mutations, filters, and rights.
**Execution status:** Not run; use synthetic customer records only.

| ID | Test | Expected result |
|---|---|---|
| CUST-01 | Open Customers with module access and no mutation rights. | Active customers are visible; Add/Edit/Delete controls are absent. |
| CUST-02 | Add a customer with valid required values. | One customer is created with normalized code and audit stamp. |
| CUST-03 | Submit duplicate code, blank required fields, and overlong values. | Each invalid submission is rejected without an unintended row. |
| CUST-04 | Edit a customer, then soft-delete and restore it as Admin. | Changes persist; deleted row is hidden to User and restorable by Admin. |
| CUST-05 | Call customer mutation RPC without its right. | Server rejects the call and customer data remains unchanged. |

Check search and status filters at desktop and narrow viewport widths.
