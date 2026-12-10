# QA-08: Block, Soft Delete, and Restore

**Scope:** Account lifecycle, user soft delete/restore, and last-Superadmin safety.
**Execution status:** Not run; use disposable accounts in a test database.

| ID | Test | Expected result |
|---|---|---|
| LIFE-01 | Block a User, then attempt sign-in. | Sign-in is denied; unblocking restores the prior account and rights. |
| LIFE-02 | Soft-delete a User. | ERP access is denied; account history and rights remain available for restoration. |
| LIFE-03 | Restore the deleted User. | The account returns without losing its previous role, rights, or blocked state. |
| LIFE-04 | Attempt to delete or demote the only active Superadmin. | The database rejects the operation. |
| LIFE-05 | Attempt hard DELETE on protected application rows. | The database prevents hard deletion. |

Confirm audit-log entries for successful delete/restore actions and no state change after rejected operations.
