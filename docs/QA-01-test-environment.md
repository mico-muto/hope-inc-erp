# QA-01: Isolated Test Environment

**Scope:** Safe setup and teardown for manual and automated ERP tests.
**Execution status:** Not run.

| ID | Test | Expected result |
|---|---|---|
| ENV-01 | Open the app at the documented local HTTP URL. | The sign-in page loads over HTTP; no `file://` access is needed. |
| ENV-02 | Run the smoke suite without test-account environment variables. | Public-page checks run; authenticated checks skip with an explicit reason. |
| ENV-03 | Inspect test setup for production credentials or service-role keys. | No secrets are stored in the repository or printed in logs. |
| ENV-04 | Run tests against a dedicated test Supabase project. | Test actions and fixture records are isolated from production data. |
| ENV-05 | Repeat setup after a failed test run. | Setup is idempotent and does not delete unrelated records. |

Use synthetic accounts and records only. Never point destructive/manual test scenarios at production.
