# QA-04: Session and Protected Routes

**Scope:** Session persistence, sign-out, and direct navigation.
**Execution status:** Not run; authenticated cases require a dedicated test account.

| ID | Test | Expected result |
|---|---|---|
| SES-01 | Open a protected module URL while signed out. | The app redirects to sign-in; protected data is not rendered. |
| SES-02 | Sign in, refresh a permitted module, and navigate back. | Session is handled consistently and permitted pages remain accessible. |
| SES-03 | Sign out and use browser Back to revisit a protected URL. | The signed-out user cannot regain access to protected content. |
| SES-04 | Use a blocked or soft-deleted account session. | The app rejects access and does not render module data. |
| SES-05 | Simulate a network failure during session lookup. | The app reports an auth/session error instead of showing success-shaped data. |

Check both the visible route and the Supabase network response; hiding links alone is not sufficient.
