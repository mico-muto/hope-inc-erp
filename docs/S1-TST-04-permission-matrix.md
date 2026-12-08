# S1-TST-04: Permission Matrix & Server-Side Authorization Tests (36 Rights)

**Assignee:** Eduardo Donato (`eduardodonatojr17-del`)  
**Sprint:** Sprint 1  
**Target:** Day 9  

## 1. Role & UI Visibility Matrix

| Test ID | Scenario / Role Check | Superadmin | Admin | User | Verification Method | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **TC-PERM-01** | View User Management & Rights Dialog | Allowed (All users visible) | Allowed (Users only; Superadmin accounts hidden) | Denied (Menu & route hidden) | UI Navigation + Direct URL Check | Pending Execution |
| **TC-PERM-02** | Approve Pending Users & Designate Admins | Allowed | Denied | Denied | UI Action + Server Endpoint Check | Pending Execution |
| **TC-PERM-03** | Prevent Removing/Disabling Last Superadmin | Blocked by system | N/A | N/A | Attempt disable/delete on sole Superadmin | Pending Execution |
| **TC-PERM-04** | View Soft-Deleted (`Inactive`) Rows & `stamp` Column | Visible | Visible | Hidden (Active rows only) | Check table views across modules | Pending Execution |
| **TC-PERM-05** | Module Checkbox & `All` / `None` Bulk Toggle in Rights Dialog | Updates all module rights & logs to `audit_log` | Updates assigned user rights & logs to `audit_log` | Denied | Toggle rights & inspect `audit_log` | Pending Execution |

---

## 2. Granular Rights Matrix Across All Modules (36 Rights)

*Rule: Every right must be verified on both **UI Level** (sidebar tiles, menu items, action buttons hidden/disabled when revoked) and **Server-Side Level** (direct API/route requests return `403 Forbidden` or redirect when unauthorized).*

| Module | Action / Right | UI Visibility Check (When Revoked) | Server-Side Route/API Check (When Revoked) | Superadmin | Admin (Configurable) | User (Configurable) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **User Management** | View Users | Menu hidden | Blocked | Allowed | Allowed | Denied | Pending Execution |
| **User Management** | Add User | Button hidden | Blocked | Allowed | Allowed | Denied | Pending Execution |
| **User Management** | Edit User | Button hidden | Blocked | Allowed | Allowed | Denied | Pending Execution |
| **User Management** | Block / Unblock User | Button hidden | Blocked | Allowed | Allowed | Denied | Pending Execution |
| **User Management** | Approve Pending User | Button hidden | Blocked | Allowed | Denied | Denied | Pending Execution |
| **User Management** | Designate Admin | Button hidden | Blocked | Allowed | Denied | Denied | Pending Execution |
| **User Management** | Assign Rights (Rights Dialog) | Button hidden | Blocked | Allowed | Allowed | Denied | Pending Execution |
| **Customer** | View Customer List | Tile/Menu hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Customer** | Add Customer | Add button hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Customer** | Edit Customer | Edit button hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Customer** | Delete / Restore Customer | Delete/Restore hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product** | View Product List | Tile/Menu hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product** | Add Product | Add button hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product** | Edit Product | Edit button hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product** | Delete / Restore Product | Delete/Restore hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product (Price Hist)** | View Price History | Section hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Product (Price Hist)** | Add / Edit / Delete Price | Action buttons hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | View Departments & Jobs | Menu hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | Add / Edit / Delete Dept & Job | Action buttons hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | View Employees | Tile/Menu hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | Add / Edit / Delete Employee | Action buttons hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | View Job History & Salary | Timeline & salary hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Human Resources** | Add / Edit / Delete Job History | Action buttons hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Sales** | View Sales Transactions | Tile/Menu hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Sales** | Create / Edit Sale & Line Items | Action buttons hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Sales** | Delete / Restore Sale | Delete/Restore hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Sales** | Record Payment & View Balance | Payment UI hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 1: Product Master List | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 2: Active Employees | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 3: All Employees | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 4: Employee Job History | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 5: Top Customers | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 6: Top Products | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Report 7: Top Sales | Report option hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Reports** | Print / Save Report as PDF | Print/Export hidden | Blocked | Allowed | Per-Right | Per-Right | Pending Execution |
| **Audit** | View `audit_log` | Audit viewer hidden | Blocked | Allowed | Denied | Denied | Pending Execution |
