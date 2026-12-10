# QA-21: End-to-End Regression and Sign-Off

**Scope:** A complete least-privilege workflow from account setup through reporting.
**Execution status:** Not run; requires a dedicated Supabase test project.

| ID | Test | Expected result |
|---|---|---|
| E2E-01 | Register a test User, confirm email, approve it as Superadmin, and grant selected rights. | User can sign in and sees only assigned modules. |
| E2E-02 | Create customer, product, price history, employee, and job-history fixtures. | Each authorized workflow persists valid records and audit stamps. |
| E2E-03 | Create a sale using a dated product price and add a valid payment. | Sale total, paid amount, and balance agree with the fixture calculations. |
| E2E-04 | Run the permitted reports, then revoke a report right and retry. | Authorized report works; revoked report is denied server-side. |
| E2E-05 | Log defects, retest fixes, and clean up only identified test fixtures. | Sign-off records executed/not-run cases and no production data is touched. |

Release sign-off requires all critical authorization and data-integrity cases to pass; document environment-specific skips.
