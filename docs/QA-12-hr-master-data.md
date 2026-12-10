# QA-12: HR Master Data

**Scope:** Department, job, and employee master-data workflows.
**Execution status:** Not run; use synthetic employee data.

| ID | Test | Expected result |
|---|---|---|
| HR-01 | List departments, jobs, and employees with HR module access. | Active rows appear; sensitive fields follow the authorized view. |
| HR-02 | Add and edit a department and a job with valid values. | Changes persist and appear after reload. |
| HR-03 | Add and edit an employee using valid dates and references. | Employee is saved with selected job/department references. |
| HR-04 | Submit invalid dates, missing required values, and duplicate identifiers. | Validation prevents the write and reports a useful error. |
| HR-05 | Call an HR mutation without its action right. | Server rejects it and the row remains unchanged. |

Use fictitious names and avoid entering real salary or personal data.
