# infoman2Lec

## Supabase Auth setup

The sign-in page uses Supabase Auth with the project's URL and publishable key configured in `index.html`. In the Supabase dashboard, enable the Email provider and set the Site URL under **Authentication → URL Configuration** to the URL where this page is served. Add the exact local or deployed `dashboard.html` URL to the allowed redirect URLs; sign-up confirmation links return to that dashboard.

For local testing, open a terminal in the project folder, run `python -m http.server 8000`, and leave that terminal running while using the app. Open `http://localhost:8000/index.html`. Opening `index.html` directly as a `file://` URL may prevent the Supabase client module from loading, and confirmation links to localhost fail whenever the local server is stopped. In Supabase **Authentication → URL Configuration**, set the local Site URL to `http://localhost:8000` and allow `http://localhost:8000/**`. Localhost only works on the same computer; deploy the site and allow its HTTPS URL to confirm email on another device.

Supabase's default email service is for testing and restricts recipients; configure valid custom SMTP for general delivery. The sign-in page supports confirmation resend, reset-password requests, and password recovery links, but it cannot fix mail-provider or dashboard URL configuration errors.

## Accounts, roles and rights (Sprint 1)

Run these once in the Supabase **SQL editor**, in this order:

1. `HopeDB_audit.sql` – the HOPE tables, sample data and audit triggers.
2. `db/sprint1_users_and_rights.sql` – accounts, roles, the 36-right catalogue, sign-up handling and the functions the pages call.
3. The commented block at the end of `db/sprint1_users_and_rights.sql` – put in each team member's e-mail to make them Superadmin, then run it. Each member then uses **Create account** (or **Reset password** if they already signed up) with that e-mail.

Keep **Confirm email** turned on under **Authentication → Providers → Email**: a seeded or Admin-added e-mail gets its role as soon as someone signs up with it, so the address must be proven.

How it works:

| Page | What it does |
| --- | --- |
| `index.html` | Sign in, create account (starts as a pending User), reset password, set password from an e-mailed link. Pending and blocked accounts are signed out with a message. |
| `dashboard.html` | Sidebar, live counts and module tiles follow the user's role and rights. Modules not built yet show "Soon". |
| `users.html` | User Management for Admins and Superadmins: add, edit, block/unblock, rights. A Superadmin also approves sign-ups and assigns roles. |

Shared code lives in `js/app-shell.js` (session check, rights, sidebar). Every check is repeated in the database (row-level security and the `admin_*` / `superadmin_*` functions), so hiding a button is never the only protection. Every change to accounts and rights is written to `audit_log`.

Add User sends a one-time set-password link through Supabase's e-mail; the default Supabase mailer allows only a few e-mails per hour, so set up custom SMTP before inviting many people.

The old `AdminDashboard/` prototype calls `/api/...` endpoints that do not exist; `dashboard.html` and `users.html` replace it.