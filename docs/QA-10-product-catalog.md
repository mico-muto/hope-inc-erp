# QA-10: Product Catalog

**Scope:** Product visibility and product CRUD authorization.
**Execution status:** Not run; use synthetic products only.

| ID | Test | Expected result |
|---|---|---|
| PROD-01 | Grant a regular User the Product module only. | Active products are visible; Status and Stamp fields are not exposed. |
| PROD-02 | Open a soft-deleted product as User and as Admin. | User cannot see it; Admin can inspect and restore it. |
| PROD-03 | Add, edit, soft-delete, and restore a product with matching rights. | Each action succeeds once and updates the list correctly. |
| PROD-04 | Attempt product writes without the corresponding action right. | The RPC rejects each write; no product value changes. |
| PROD-05 | Search by product code, description, and unit. | Matching rows are found without changing records. |

The view-only scenario must not require Add, Edit, or Delete rights.
