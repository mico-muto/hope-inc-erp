# QA-19: Employee and Job-History Reports

**Scope:** Active/all employee reports and job-history report confidentiality.
**Execution status:** Not run; requires synthetic employees and report rights.

| ID | Test | Expected result |
|---|---|---|
| EMPREP-01 | Run Active Employees with active and separated fixtures. | Only non-separated, non-deleted employees appear. |
| EMPREP-02 | Run All Employees with active and separated fixtures. | Both employment states appear; soft-deleted records do not. |
| EMPREP-03 | Use the job-history employee picker. | Only eligible non-deleted employees are selectable. |
| EMPREP-04 | Run job history for a selected employee with the correct right. | Effective dates and salary values match synthetic source history. |
| EMPREP-05 | Revoke the job-history report right and call the picker/RPC. | Server denies access; salary is not returned. |

Do not use production employee records for screenshots or test logs.
