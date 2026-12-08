# User Management Test Cases

**Project:** Hope, Inc. ERP  
**Sprint:** Sprint 1  
**Task ID:** S1-TST-03  
**Prepared by:** Neo Carl Opriasa  
**Module:** User Management  
**Status:** Test cases prepared — execution pending

---

## 1. Testing Objective

Verify that the User Management module correctly supports viewing, searching, filtering, adding, editing, approving, blocking, and managing user access according to the assigned role.

## 2. Test Scope

The test cases cover:

- Viewing the user list.
- Searching for users.
- Filtering users by status.
- Adding a user.
- Editing user information.
- Assigning and changing roles.
- Approving pending users.
- Blocking and unblocking accounts.
- Assigning module and action rights.
- Enforcing restrictions for Admin and Superadmin accounts.

The complete permission matrix across all roles and 36 rights is outside this document's scope.

## 3. Test Preconditions

1. The application is running and connected to its database.
2. A Superadmin test account is available.
3. An Admin test account is available.
4. A regular User test account is available.
5. A pending user account is available.
6. Test accounts and records are prepared without using real personal information.
7. The tester can access the User Management module with an authorized account.

## 4. Test Cases

### A. User List, Search, and Filtering

| Test ID | Test Scenario | Test Steps | Expected Result |
|---|---|---|---|
| UM-001 | Open User Management | Log in as an authorized Admin or Superadmin. Open User Management. | User Management page loads and displays the user list. |
| UM-002 | Display user information | Open the user list and inspect the displayed records. | User records display their available identifying information, role, and status. |
| UM-003 | Search for an existing user | Enter an existing user's name or email in the search field. | Matching user records are displayed. |
| UM-004 | Search for a nonexistent user | Enter a name or email that does not exist. | No matching user is displayed, and the page remains usable. |
| UM-005 | Clear the search field | Search for a user, then clear the search field. | The complete user list is displayed again. |
| UM-006 | Filter users by status | Select each available status tab. | The list displays users matching the selected status. |
| UM-007 | Search and filter together | Apply a status filter and enter a search term. | Results satisfy both the search term and selected filter. |

### B. Adding and Editing Users

| Test ID | Test Scenario | Test Steps | Expected Result |
|---|---|---|---|
| UM-008 | Open Add User dialog | Click the Add User button. | The Add User dialog opens. |
| UM-009 | Add a user with valid information | Enter valid first name, last name, email, and permitted role information. Submit the form. | The user is created successfully and appears in the user list. |
| UM-010 | Add a user with missing required fields | Leave a required field blank and submit. | Validation prevents submission and identifies the required information. |
| UM-011 | Add a user with invalid email | Enter an invalid email address and submit. | The system rejects the invalid email address. |
| UM-012 | Add a user with an existing email | Enter an email address already assigned to another account. Submit the form. | The system prevents duplicate account creation and displays an appropriate error. |
| UM-013 | Edit existing user information | Open an existing user's edit dialog, change permitted information, and save. | The updated information is saved and reflected in the user list. |
| UM-014 | Cancel adding or editing | Open the Add User or Edit User dialog, make changes, and cancel. | The dialog closes without saving the unsaved changes. |

### C. Roles and Account Approval

| Test ID | Test Scenario | Test Steps | Expected Result |
|---|---|---|---|
| UM-015 | Verify default role for a new account | Register or create a new account using the applicable account-creation flow. Inspect its assigned role. | A newly registered account defaults to User unless an authorized process assigns another role. |
| UM-016 | Approve a pending user | Log in as an authorized account. Select a pending user and perform the approval action. | The account is approved and its status is updated. |
| UM-017 | Attempt unauthorized role assignment | Log in as a regular User and attempt to change an account's role. | The system denies the unauthorized operation. |
| UM-018 | Admin attempts to manage a Superadmin | Log in as Admin and attempt to edit or change a Superadmin account. | Admin cannot manage Superadmin accounts. |
| UM-019 | Superadmin manages another user's role | Log in as Superadmin and change another eligible user's role. | The role change succeeds and is reflected in the user record. |
| UM-020 | Prevent self-elevation | Log in as a regular User and attempt to promote the same account to Admin or Superadmin. | The user cannot elevate their own privileges. |

### D. Blocking and Unblocking Accounts

| Test ID | Test Scenario | Test Steps | Expected Result |
|---|---|---|---|
| UM-021 | Block a regular user | Log in as an authorized administrator and block an eligible User account. | The account becomes blocked. |
| UM-022 | Unblock a blocked user | Select a blocked User account and perform the unblock action. | The account becomes unblocked. |
| UM-023 | Verify blocked account access | Attempt to log in using a blocked account. | The blocked account cannot access protected application features. |
| UM-024 | Prevent blocking the last Superadmin | Attempt to block the only remaining Superadmin account. | The operation is rejected to protect the last Superadmin account. |
| UM-025 | Prevent Superadmin from blocking own account | Log in as Superadmin and attempt to block the same account. | The system prevents the Superadmin from blocking their own account. |

### E. Module and Action Rights

| Test ID | Test Scenario | Test Steps | Expected Result |
|---|---|---|---|
| UM-026 | Open user rights dialog | Select an eligible user and open the rights management dialog. | The rights dialog displays available modules and their configurable rights. |
| UM-027 | Assign module rights | Select an eligible module and assign permitted rights. Save the changes. | The selected rights are saved for the user. |
| UM-028 | Remove assigned rights | Open the rights dialog, remove an assigned right, and save. | The removed right is no longer assigned to the user. |
| UM-029 | Verify unauthorized rights management | Log in as a regular User and attempt to modify another user's rights. | The operation is denied. |
| UM-030 | Verify server-side authorization | Attempt a restricted user-management operation without the required permission, bypassing the normal UI if necessary. | The server rejects the unauthorized request; hiding a button alone is not sufficient. |

## 5. Test Execution Record

Record the actual outcome of each test when execution begins.

| Test ID Range | Execution Status |
|---|---|
| UM-001 to UM-007 | Not Run |
| UM-008 to UM-014 | Not Run |
| UM-015 to UM-020 | Not Run |
| UM-021 to UM-025 | Not Run |
| UM-026 to UM-030 | Not Run |

### Execution Result Definitions

- **Pass:** Actual result matches the expected result.
- **Fail:** Actual result differs from the expected result.
- **Blocked:** Testing cannot proceed because of an environment, dependency, or access issue.
- **Not Run:** Test has not yet been executed.

## 6. Defect Reporting

For every failed test, record:

- Test ID
- Defect title
- Preconditions
- Steps to reproduce
- Expected result
- Actual result
- Screenshot or other evidence
- Severity and priority
- Defect status

## 7. Completion Criteria

Testing is considered complete when:

1. All applicable test cases have been executed.
2. Results have been recorded.
3. Failed cases have corresponding defect reports.
4. Critical user-management and authorization defects have been reported.
5. Test results have been reviewed and documented.

---

**Deliverable:** S1-TST-03 — User Management Test Cases  
**Prepared by:** Neo Carl Opriasa  
**Execution status:** Pending