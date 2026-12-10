# QA-16: Soft Delete and Record Integrity

**Scope:** Reversible deletes, child records, and referential integrity.
**Execution status:** Not run; use disposable records in a test database.

| ID | Test | Expected result |
|---|---|---|
| DEL-01 | Soft-delete a parent with dependent records. | Behavior follows the documented relationship rule; no child history is silently lost. |
| DEL-02 | Delete a product referenced by sales history. | Historical sale data remains readable and internally consistent. |
| DEL-03 | Restore a soft-deleted record. | The original key and retained history are restored, not duplicated. |
| DEL-04 | Attempt hard delete through the client REST interface. | Database trigger/policy rejects destructive deletion. |
| DEL-05 | Inspect audit log after delete and restore. | Each successful transition is recorded with the correct action. |

Document actual constraint behavior before calling a scenario a defect; do not assume cascades.
