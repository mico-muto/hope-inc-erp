# QA-07: Server-Side Authorization

**Scope:** Verify database policies and RPC checks independently of the UI.
**Execution status:** Not run; use only the dedicated Supabase test project.

| ID | Test | Expected result |
|---|---|---|
| AUTHZ-01 | Call a module SELECT as a User without that module right. | No protected rows are returned. |
| AUTHZ-02 | Call a module mutation RPC without its action right. | The server rejects the request; database state is unchanged. |
| AUTHZ-03 | Call each admin-only user-management RPC as a regular User. | The server rejects each call. |
| AUTHZ-04 | Call a report RPC without its specific report right. | The server rejects the call even if the Reports page is open. |
| AUTHZ-05 | Repeat one authorized call with a least-privilege User. | Only the explicitly granted action succeeds. |

Record sanitized RPC names and error codes only. Never test with a service-role key in the browser.
