# QA-13: Job History and Salary Visibility

**Scope:** Effective-dated employee job history and salary access boundaries.
**Execution status:** Not run; requires test roles and synthetic salary amounts.

| ID | Test | Expected result |
|---|---|---|
| JOBH-01 | Grant HR module access without job-history view right. | Job-history data and salary are not returned. |
| JOBH-02 | Grant `JOBHIST_VIEW` and inspect the history timeline. | Authorized rows display in effective-date order. |
| JOBH-03 | Add a history row with active employee, job, and department. | Row is saved with the requested effective date and salary. |
| JOBH-04 | Use an inactive reference or invalid/negative salary. | Server rejects the row and leaves history unchanged. |
| JOBH-05 | Call job-history SELECT/RPC without view right. | Server blocks access; hiding the UI is not the only control. |

Inspect the browser response payload as well as visible columns for salary leakage.
