# infoman2Lec

## Supabase Auth setup

The sign-in page uses Supabase Auth with the project's URL and publishable key configured in `index.html`. In the Supabase dashboard, enable the Email provider and set the Site URL under **Authentication → URL Configuration** to the URL where this page is served. Add the exact local or deployed `dashboard.html` URL to the allowed redirect URLs; sign-up confirmation links return to that dashboard.

For local testing, open a terminal in the project folder, run `python -m http.server 8000`, and leave that terminal running while using the app. Open `http://localhost:8000/index.html`. Opening `index.html` directly as a `file://` URL may prevent the Supabase client module from loading, and confirmation links to localhost fail whenever the local server is stopped. In Supabase **Authentication → URL Configuration**, set the local Site URL to `http://localhost:8000` and allow `http://localhost:8000/**`. Localhost only works on the same computer; deploy the site and allow its HTTPS URL to confirm email on another device.

Supabase's default email service is for testing and restricts recipients; configure valid custom SMTP for general delivery. The sign-in page supports confirmation resend, reset-password requests, and password recovery links, but it cannot fix mail-provider or dashboard URL configuration errors.

## Accounts, roles and rights (Sprint 1)

Run these files in the Supabase **SQL editor**, in this order:

1. `db/sprint0_hope_base.sql` – HOPE tables, stamps, audit triggers, and shared helpers. This is the Supabase-compatible replacement for the supplied `HopeDB_audit.sql.txt`; do not run the original script, which contains destructive `DROP TABLE` statements and duplicate table definitions.
2. `db/sprint1_users_and_rights.sql` – accounts, roles, the 36-right catalogue, sign-up handling, and user-management functions. Re-run this file in an existing project after updates to refresh the role-based access functions.
3. `db/sprint2_customers.sql` – customer policies and permission-checked CRUD.
4. `db/sprint2_products.sql` – product and price-history policies and CRUD.
5. `db/sprint3_hr.sql` – employee, job, department, and job-history policies and CRUD.
6. `db/sprint4_sales.sql` – sales, details, and payment workflows.
7. `db/sprint4_reports.sql` – the seven read-only reports.
8. `db/seed_sample_data.sql` – run this to populate the dashboards and reports with demo records. It is safe to re-run and keeps existing records.
9. The commented block at the end of `db/sprint1_users_and_rights.sql` – replace the example e-mail addresses with the initial Superadmin addresses and run it. Each member then creates an account (or resets their password if already registered).

Shortcut for steps 3–8: after steps 1 and 2 have been run once, paste `db/setup_modules_and_sample_data.sql` into the SQL editor and run it. It is those six files joined in order, and it is safe to re-run. If you edit one of the six files, rebuild it or run the edited file on its own.

Official HOPE records: to load the full dataset from the course's `HopeDB_audit.sql.txt` (82 customers, 57 products, 32 employees, 124 sales, 165 payments, and so on), run `db/seed_hopedb_official.sql` in the SQL editor after the setup files. It contains only that file's data, adapted to these tables (`payterm` is loaded into `payterms`), and never drops or deletes anything. It is safe to re-run.

Keep **Confirm email** turned on under **Authentication → Providers → Email**: a seeded or Admin-added e-mail gets its role as soon as someone signs up with it, so the address must be proven.

Regular accounts start with no module permissions. A Superadmin or Admin must open **User Management**, select the account, choose **Rights**, enable each required module and its actions, and save. If every tile is locked on the dashboard, the signed-in account has no module permissions yet; sign in as the initial Superadmin to grant them.

The customer, product, HR, sales and report pages read live Supabase data; they do not create demo rows automatically. To see example outputs, run `db/seed_sample_data.sql` in the Supabase SQL editor after steps 1–7. It adds active sample records and transactions (the demo reports total $884.50). Do not run the legacy `HopeDB_audit.sql.txt`; it drops tables and is not the Supabase setup script.

How it works:

| Page | What it does |
| --- | --- |
| `index.html` | Sign in, create account (starts as a pending User), reset password, set password from an e-mailed link. Pending and blocked accounts are signed out with a message. |
| `dashboard.html` | Responsive, role-aware workspace: Users see assigned modules and their own activity summaries; Admins see operational tools and their own activity summaries; Superadmins see system-wide activity with a link to full audit details. Live counts and module tiles follow the user's rights. |
| `users.html` | User Management for Admins and Superadmins: add, edit, block/unblock, soft-delete/restore accounts, and manage rights. Deletion disables ERP access but keeps account history and rights for restoration. A Superadmin also approves sign-ups and assigns roles. |
| `customers.html` | Customer list, search and status filters; permission-controlled add/edit/delete/restore. Admins can view inactive rows and stamps. |
| `products.html` | Admins and Superadmins manage products and effective-dated price history. A regular User can open Products after an Admin grants the `PRODUCT` module in User Management → Rights; Users see active products and prices only, without Status or Stamp audit fields. The Products tile appears on their dashboard when that module is granted. |
| `hr.html` | Employee, job, department, and employee job-history management. |
| `sales.html` | Sales transactions, historical-price line totals, and payment balances. |
| `reports.html` | Seven read-only reports, with print and PDF export. |

Shared code lives in `js/app-shell.js` (session check, rights, sidebar). Every check is repeated in the database (row-level security and the `admin_*` / `superadmin_*` functions), so hiding a button is never the only protection. Every change to accounts and rights is written to `audit_log`.

Add User sends a one-time set-password link through Supabase's e-mail; the default Supabase mailer allows only a few e-mails per hour, so set up custom SMTP before inviting many people.

`AdminDashboard/Admin.html` and `AdminDashboard/SuperAdmin.html` are legacy links that redirect to the shared Supabase-backed `dashboard.html`. It loads the signed-in role and module rights from `my_access()`; Superadmins manage all accounts and roles, Admins manage User accounts and rights, and regular Users see only assigned modules. Dashboard counts and recent activity are returned by one `dashboard_stats()` request. Users and Admins see only their own activity summaries; Superadmins can open the full audit log and before-and-after details.