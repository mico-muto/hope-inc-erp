# QA-05: User Management Regression

**Scope:** Listing, filtering, account actions, and role boundaries.
**Execution status:** Not run; use separate Admin and Superadmin test accounts.

| ID | Test | Expected result |
|---|---|---|
| UM-01 | Admin opens User Management. | Regular User accounts are listed; Admin/Superadmin targets are not manageable. |
| UM-02 | Superadmin opens User Management and filters pending accounts. | Authorized account rows and statuses are shown accurately. |
| UM-03 | Add a User with a valid email, then with a duplicate email. | The first add succeeds; the duplicate is rejected with no extra row. |
| UM-04 | Admin attempts to assign the Admin or Superadmin role directly. | Role escalation is rejected server-side. |
| UM-05 | User opens User Management by direct URL and invokes an admin RPC. | Page access is blocked and the RPC is rejected. |

Inspect audit entries for successful state changes and confirm failed attempts changed no records.
