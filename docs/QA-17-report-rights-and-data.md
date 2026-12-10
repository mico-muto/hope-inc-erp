# QA-17: Report Rights and Data Access

**Scope:** Report-specific rights and authorization of report RPCs.
**Execution status:** Not run; use test accounts with separate report grants.

| ID | Test | Expected result |
|---|---|---|
| REP-01 | Open Reports with module access but no individual report rights. | No unauthorized report data is displayed. |
| REP-02 | Grant one report right and call its RPC. | Only that authorized report returns data. |
| REP-03 | Revoke the report right and call the RPC directly. | Server rejects the call even if the page was already loaded. |
| REP-04 | Call all seven report RPCs with an account granted each right in turn. | Each function enforces its corresponding right. |
| REP-05 | Compare report output with the synthetic source records. | Counts, ordering, and totals match expected fixtures. |

Capture only synthetic results in test evidence; reports may contain sensitive personnel data.
