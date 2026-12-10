# QA-02: Registration and Account Approval

**Scope:** Supabase sign-up, pending status, approval, and rejection paths.
**Execution status:** Not run; requires a dedicated Supabase test project and test inbox.

| ID | Test | Expected result |
|---|---|---|
| REG-01 | Register with a new valid email and confirm the email. | One pending User account is linked; it is not approved by sign-up. |
| REG-02 | Register again using the same email. | Duplicate registration is rejected without creating another app account. |
| REG-03 | Sign in before approval. | Access is denied and the pending-account message is shown. |
| REG-04 | Approve the pending account as Superadmin, then sign in. | The account can access its User workspace. |
| REG-05 | Attempt approval as Admin and as User. | The server rejects both unauthorized calls; no account state changes. |

Verify the account and audit log in the test database after each state-changing step.
