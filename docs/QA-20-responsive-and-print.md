# QA-20: Responsive Navigation and Report Output

**Scope:** Layout smoke checks, keyboard navigation, and report printing.
**Execution status:** Not run; browser checks should use a local test server.

| ID | Test | Expected result |
|---|---|---|
| VIEW-01 | Open each page at desktop width and at a narrow mobile width. | No horizontal page overflow hides primary actions or navigation. |
| VIEW-02 | Open and close the mobile sidebar using keyboard and pointer. | Menu state is operable, labelled, and does not trap the user. |
| VIEW-03 | Tab through sign-in and module forms. | Focus is visible and follows a logical order. |
| VIEW-04 | Print each report. | Report data is readable; navigation and unrelated controls are not printed. |
| VIEW-05 | Enable reduced-motion preference and navigate. | Motion is reduced without breaking state changes or focus feedback. |

These are visual/accessibility checks and do not replace database authorization tests.
