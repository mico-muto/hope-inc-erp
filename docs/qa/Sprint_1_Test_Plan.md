# Sprint 1 QA Test Plan & Acceptance Criteria (S1-TST-01)

## 1. Scope & Objective

This test plan defines the testing scope, objectives, and acceptance criteria for the Sprint 1 core features of the Hope, Inc. ERP system.

The testing scope includes:

1. User Login & Logout
2. Password Reset / Set Password
3. User Registration
4. Main Landing Page / Dashboard Navigation
5. Role-Based Access Control

The objective is to verify that users can securely authenticate, access authorized modules, and perform only the actions permitted by their assigned roles and rights.

## 2. Testing Objectives

- Verify successful login and logout behavior.
- Verify that invalid credentials and blocked accounts cannot access the system.
- Verify password reset and password security requirements.
- Verify registration and default account permissions.
- Verify that dashboard navigation reflects assigned user rights.
- Verify that unauthorized access is prevented, including direct requests to protected resources.

## 3. Test Scope

### 3.1 In Scope

- Authentication and session management.
- Registration and account status.
- Password reset and password updates.
- Dashboard navigation and module visibility.
- Role-based and permission-based access control.
- Authorization checks for protected operations.

### 3.2 Out of Scope

- Detailed individual test case execution records assigned to other Sprint 1 QA tasks.
- Full regression testing of modules outside the Sprint 1 scope.
- Performance and load testing unless separately assigned.

## 4. User Roles

The following roles will be considered during testing:

| Role | Expected Access |
|---|---|
| Superadmin | Full system access and system administration |
| Admin | Manages permitted users, modules, and user rights; cannot manage Superadmin accounts |
| User | Accesses only modules and actions granted by an Admin |

Newly registered accounts should receive the default User role and remain subject to the required approval process.

## 5. Acceptance Criteria

### 5.1 User Login & Logout

- **AC-1.1 Valid Credentials:** Given a registered active user, when they enter correct credentials, then they are authenticated and redirected to the dashboard.
- **AC-1.2 Invalid Credentials:** Given any user, when they enter incorrect credentials, then access is denied with a generic error message.
- **AC-1.3 Blocked Account Prevention:** Given a blocked user, when they attempt to log in using valid credentials, then access is denied.
- **AC-1.4 Session Logout:** Given an authenticated user, when they click Logout, then their session is terminated and they are redirected to the sign-in screen.

### 5.2 Password Reset / Set Password

- **AC-2.1 Reset Link Request:** Given a registered user, when they request a password reset, then the system provides a secure reset process.
- **AC-2.2 Token Expiry:** Given an expired or previously used reset token, when the user attempts to reset their password, then the system rejects the request.
- **AC-2.3 Password Security:** Passwords must be stored securely as salted hashes and never as plain text.

### 5.3 User Registration

- **AC-3.1 Account Creation:** Given a visitor submitting valid registration details, then an account is created with the default User role and pending approval status.
- **AC-3.2 Duplicate Email:** Given an email address already registered, when another registration uses that email, then the system rejects the duplicate.
- **AC-3.3 Default Permissions:** A newly registered user must not receive elevated administrative privileges.

### 5.4 Dashboard Navigation

- **AC-4.1 Role-Based Navigation:** Given an authenticated user, when they open the dashboard, then only modules and navigation options permitted by their assigned rights are available.
- **AC-4.2 Unauthorized Navigation:** Given a user without permission, when they attempt to access a restricted module, then access is denied.
- **AC-4.3 Direct Access Protection:** Protected operations must enforce authorization on the server, not merely hide unauthorized buttons or navigation links.

### 5.5 User Management and Access Control

- **AC-5.1 Admin Restrictions:** Admin users cannot view or manage Superadmin accounts.
- **AC-5.2 User Restrictions:** Users cannot change their own role or grant themselves additional permissions.
- **AC-5.3 Superadmin Protection:** The system must prevent the removal or blocking of the last active Superadmin.
- **AC-5.4 Permission Enforcement:** Users can perform only actions explicitly granted by their assigned rights.

## 6. Test Approach

Testing will use the following approaches:

1. **Functional Testing:** Verify that each feature behaves according to its requirements.
2. **Positive Testing:** Verify that valid inputs and authorized actions succeed.
3. **Negative Testing:** Verify that invalid inputs and unauthorized actions are rejected.
4. **Role-Based Testing:** Verify behavior using Superadmin, Admin, and User accounts.
5. **Access Control Testing:** Verify that protected operations enforce authorization on the server.
6. **Smoke Testing:** Verify that the login process and main dashboard load and function correctly.

## 7. Test Environment

Testing will be conducted using:

- Application: Hope, Inc. ERP
- Browser: Google Chrome
- Development Environment: Local development setup
- Code Editor: Visual Studio Code
- Backend: Configured Supabase environment
- Test Accounts: Dedicated Superadmin, Admin, and User accounts

Test credentials must be kept private and must not be committed to the repository.

## 8. Entry Criteria

Testing may begin when:

- The required application features are available in the test environment.
- The application can connect to its configured backend.
- Required test accounts are available.
- The relevant requirements and acceptance criteria are understood.

## 9. Exit Criteria

The Sprint 1 QA activities are considered complete when:

- All assigned test activities have been executed.
- Acceptance criteria have been evaluated.
- Critical and high-priority defects have been reported.
- Relevant test evidence has been documented.
- Outstanding issues and limitations have been communicated.

## 10. Defect Reporting

Any discovered defect should include:

- Defect ID
- Summary and description
- Environment and browser
- Preconditions
- Steps to reproduce
- Expected result
- Actual result
- Severity and priority
- Screenshot or other supporting evidence

## 11. Test Deliverables

The Sprint 1 QA deliverables include:

- Sprint 1 QA Test Plan and Acceptance Criteria (S1-TST-01)
- User Management Test Cases (S1-TST-03)
- Automated Login and Main Page Smoke Test (S1-TST-05)

Detailed test case matrices and execution results should remain in their respective QA deliverables.
