# S1-TST-02: Authentication & Password Reset Test Cases

**Assignee:** Eduardo Donato (`eduardodonatojr17-del`)  
**Sprint:** Sprint 1  
**Target:** Day 7  

## Test Cases

| Test ID | Module / Feature | Test Scenario | Steps to Reproduce | Expected Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **TC-AUTH-01** | Register | Valid user registration starts as pending | 1. Open Register page.<br>2. Enter valid employee/user details and submit. | Account is created with status set to `Pending`. User cannot log in until approved by Superadmin. | Pending Execution |
| **TC-AUTH-02** | Register | Registration with duplicate email/username | 1. Open Register page.<br>2. Submit an already registered email or username. | System blocks registration and displays a validation error message. | Pending Execution |
| **TC-AUTH-03** | Login | Login with valid active credentials | 1. Open Login page.<br>2. Enter valid username/email and correct password.<br>3. Click Login. | User is authenticated, session is created, and user is redirected to the main dashboard. | Pending Execution |
| **TC-AUTH-04** | Login | Login with invalid password | 1. Open Login page.<br>2. Enter valid email and wrong password.<br>3. Click Login. | Access is denied with an invalid credentials error; no session is created. | Pending Execution |
| **TC-AUTH-05** | Login | Blocked or Pending user attempts login | 1. Attempt to log in using an account marked as `Blocked` or `Pending`. | System prevents sign-in and displays an account blocked/inactive notice. | Pending Execution |
| **TC-AUTH-06** | Logout | User logs out of active session | 1. While logged in, click Logout.<br>2. Click browser Back button or access a protected route. | Session is destroyed and user is redirected to Login page; protected routes cannot be accessed. | Pending Execution |
| **TC-AUTH-07** | Set Password | First-time login one-time set-password link | 1. Open one-time set-password link for a newly seeded/approved account.<br>2. Enter new valid password and confirm. | Password is hashed and saved; one-time link is invalidated; user can now log in with the new password. | Pending Execution |
| **TC-AUTH-08** | Reset Password | Request password reset token | 1. Click "Forgot Password" on Login page.<br>2. Enter registered email and submit. | System generates a hashed reset token with expiry and sends/logs the reset link. | Pending Execution |
| **TC-AUTH-09** | Reset Password | Reset password using a valid token | 1. Open valid, unexpired password reset link.<br>2. Enter new password and submit. | Password is updated in `app_user`, token `used` flag is set, and user can log in with the new password. | Pending Execution |
| **TC-AUTH-10** | Reset Password | Attempt reset using an **expired** token | 1. Open a password reset link past its expiration time.<br>2. Attempt to submit a new password. | System rejects the request and displays an expired token error message. | Pending Execution |
| **TC-AUTH-11** | Reset Password | Attempt reset using a **reused** token | 1. Open a password reset link that was already used in TC-AUTH-09.<br>2. Attempt to reset the password again. | System rejects the reused token and prevents password modification. | Pending Execution |
