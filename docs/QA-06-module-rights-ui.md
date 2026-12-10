# QA-06: Module and Action Rights in the UI

**Scope:** Rights dialog, module checkboxes, action controls, and navigation.
**Execution status:** Not run; requires disposable User accounts.

| ID | Test | Expected result |
|---|---|---|
| RIGHT-UI-01 | Give a User one module right and sign in as that User. | Only the granted module appears in navigation and dashboard actions. |
| RIGHT-UI-02 | Revoke that module right and refresh. | Its navigation item and data access disappear. |
| RIGHT-UI-03 | Grant module access but revoke Add/Edit/Delete action rights. | Read access remains; corresponding mutation controls are absent. |
| RIGHT-UI-04 | Toggle a module off in the Rights dialog. | Child action rights cannot remain selected under a disabled module. |
| RIGHT-UI-05 | Save rights and reopen the dialog. | Saved rights persist and match the checkboxes shown. |

Repeat with Customer, Product, HR, Sales, and Reports modules; do not infer one module's behavior from another.
