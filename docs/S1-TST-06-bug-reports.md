# S1-TST-06: Sprint 1 Bug Reports & Fix Verification Log

**Assignee:** Eduardo Donato (`eduardodonatojr17-del`)  
**Sprint:** Sprint 1  
**Target:** Day 9  

## 1. Defect & Bug Tracking Log

*Note: Log any defects discovered during S1-TST-02 (Auth/Reset) and S1-TST-04 (36-Right Permission Matrix) execution below. If no defects remain open prior to Sprint 1 sign-off, mark status as Verified Clean.*

| Bug ID | Related Feature / PR | Severity | Summary & Steps to Reproduce | Expected vs. Actual Behavior | Assigned Dev | Fix PR / Commit | Verification Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **BUG-S1-01** | Auth / Session (`S1-DEV-03`) | High | *Template Entry:* Attempt login with a `Blocked` or `Pending` user account. | **Expected:** Sign-in blocked with status notice.<br>**Actual:** Pending execution against deployed Sprint 1 build. | Ricardo Gian Herrero | Pending | Ready for Test |
| **BUG-S1-02** | Reset Token (`S1-DEV-04`) | High | *Template Entry:* Reuse a password reset link after password was already updated. | **Expected:** Token rejected (`used = true`).<br>**Actual:** Pending execution against deployed Sprint 1 build. | Ricardo Gian Herrero | Pending | Ready for Test |
| **BUG-S1-03** | Permissions (`S1-DEV-07`, `S1-DEV-08`) | High | *Template Entry:* Revoke module right in Rights Dialog and access route directly via URL/API. | **Expected:** UI element hidden and server returns `403 Forbidden`.<br>**Actual:** Pending execution against deployed Sprint 1 build. | Ricardo Gian Herrero | Pending | Ready for Test |

---

## 2. Sprint 1 Fix Verification & Sign-Off Checklist

- [ ] **Authentication (`S1-DEV-02` to `S1-DEV-04`):** Registration defaults to `Pending`, blocked users cannot sign in, and expired/reused reset tokens are rejected.
- [ ] **User Management (`S1-DEV-05`, `S1-DEV-06`):** Admin manages Users only (Superadmins hidden); last remaining Superadmin cannot be disabled or deleted.
- [ ] **Permissions & Audit (`S1-DEV-07`, `S1-DEV-08`, `S1-DBA-06`):** All 36 rights enforced on both UI and server side; rights updates and user actions recorded in `audit_log`.
- [ ] **Soft Delete & Stamps:** Inactive rows hidden from standard `User` accounts with `status` and `stamp` columns concealed.
