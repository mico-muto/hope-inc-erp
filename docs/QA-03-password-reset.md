# QA-03: Password Reset and Recovery

**Scope:** Reset request, recovery link, password update, and login afterward.
**Execution status:** Not run; requires a dedicated Supabase test inbox.

| ID | Test | Expected result |
|---|---|---|
| PWD-01 | Request a reset for a registered test account. | A recovery email is requested and the page gives a safe confirmation. |
| PWD-02 | Open a valid recovery link and submit a valid new password. | Supabase accepts the update and the app routes to sign-in. |
| PWD-03 | Try the consumed recovery link again. | The reused link is rejected; the password remains unchanged. |
| PWD-04 | Try an expired recovery link. | Recovery is rejected with a useful message. |
| PWD-05 | Sign in using the new password and then the old password. | New password succeeds; old password fails. |

Do not include real reset links, email addresses, or passwords in test output.
