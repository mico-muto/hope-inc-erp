-- =====================================================================
-- Hope, Inc. ERP - Sprint 1: accounts, roles and rights
--
-- Run in the Supabase SQL editor AFTER HopeDB_audit.sql (this file reuses
-- its audit_log table and its stamp / audit / no-hard-delete triggers).
-- Safe to run more than once.
--
-- What it adds
--   user_role, app_module, app_right  catalogues (3 roles, 5 modules, 36 rights)
--   app_user                          one row per account (role, pending/approved, blocked)
--   user_permission                   one row per ticked box in the Rights dialog
--   on_auth_user_created              new Supabase sign-ups become pending Users
--   my_access() and the admin_* / superadmin_* functions the pages call
--   row-level security so the rules hold even if someone calls Supabase directly
--
-- Every change to app_user and user_permission is written to audit_log by
-- the triggers from HopeDB_audit.sql (S1-DEV-07: rights changes are logged).
-- =====================================================================


-- ---------------------------------------------------------------------
-- 0. Who is acting (S1-DBA-06)
-- ---------------------------------------------------------------------
-- Through Supabase every request logs in as 'authenticator', so take the
-- signed-in user's e-mail from the request token instead.
CREATE OR REPLACE FUNCTION audit_user() RETURNS TEXT
LANGUAGE sql STABLE AS $$
  SELECT COALESCE(
    NULLIF(current_setting('app.username', true), ''),
    NULLIF(current_setting('request.jwt.claims', true), '')::json ->> 'email',
    session_user::text);
$$;


-- ---------------------------------------------------------------------
-- 1. Catalogues
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS user_role (
  role_code  VARCHAR(12) PRIMARY KEY,
  label      VARCHAR(30) NOT NULL,
  rank       INT NOT NULL            -- higher = more powerful
);
INSERT INTO user_role VALUES
  ('superadmin', 'Superadmin', 3),
  ('admin',      'Admin',      2),
  ('user',       'User',       1)
ON CONFLICT (role_code) DO UPDATE SET label = EXCLUDED.label, rank = EXCLUDED.rank;

CREATE TABLE IF NOT EXISTS app_module (
  module_code VARCHAR(12) PRIMARY KEY,
  label       VARCHAR(40) NOT NULL,
  sort_order  INT NOT NULL
);
INSERT INTO app_module VALUES
  ('CUSTOMER', 'Customer Management',  1),
  ('PRODUCT',  'Product Management',   2),
  ('HR',       'Human Resources',      3),
  ('SALES',    'Sales Management',     4),
  ('REPORTS',  'Reports',              5)
ON CONFLICT (module_code) DO UPDATE SET label = EXCLUDED.label, sort_order = EXCLUDED.sort_order;

-- The 36 per-action rights from the Student Guide, section 3.8.
CREATE TABLE IF NOT EXISTS app_right (
  right_code  VARCHAR(40) PRIMARY KEY,
  module_code VARCHAR(12) NOT NULL REFERENCES app_module,
  label       VARCHAR(40) NOT NULL,
  sort_order  INT NOT NULL
);
INSERT INTO app_right VALUES
  ('CUSTOMER_ADD',    'CUSTOMER', 'Add Customer',    1),
  ('CUSTOMER_EDIT',   'CUSTOMER', 'Edit Customer',   2),
  ('CUSTOMER_DELETE', 'CUSTOMER', 'Delete Customer', 3),

  ('PRODUCT_ADD',     'PRODUCT', 'Add Product',     1),
  ('PRODUCT_EDIT',    'PRODUCT', 'Edit Product',    2),
  ('PRODUCT_DELETE',  'PRODUCT', 'Delete Product',  3),
  ('PRICE_ADD',       'PRODUCT', 'Add Price',       4),
  ('PRICE_EDIT',      'PRODUCT', 'Edit Price',      5),
  ('PRICE_DELETE',    'PRODUCT', 'Delete Price',    6),

  ('JOB_ADD',         'HR', 'Add Job',            1),
  ('JOB_EDIT',        'HR', 'Edit Job',           2),
  ('JOB_DELETE',      'HR', 'Delete Job',         3),
  ('DEPT_ADD',        'HR', 'Add Department',     4),
  ('DEPT_EDIT',       'HR', 'Edit Department',    5),
  ('DEPT_DELETE',     'HR', 'Delete Department',  6),
  ('EMPLOYEE_ADD',    'HR', 'Add Employee',       7),
  ('EMPLOYEE_EDIT',   'HR', 'Edit Employee',      8),
  ('EMPLOYEE_DELETE', 'HR', 'Delete Employee',    9),
  ('JOBHIST_VIEW',    'HR', 'View Job History',   10),
  ('JOBHIST_ADD',     'HR', 'Add Job History',    11),
  ('JOBHIST_EDIT',    'HR', 'Edit Job History',   12),
  ('JOBHIST_DELETE',  'HR', 'Delete Job History', 13),

  ('SALE_ADD',          'SALES', 'Add Sale',           1),
  ('SALE_EDIT',         'SALES', 'Edit Sale',          2),
  ('SALE_DELETE',       'SALES', 'Delete Sale',        3),
  ('SALEDETAIL_VIEW',   'SALES', 'View Sale Detail',   4),
  ('SALEDETAIL_ADD',    'SALES', 'Add Sale Detail',    5),
  ('SALEDETAIL_EDIT',   'SALES', 'Edit Sale Detail',   6),
  ('SALEDETAIL_DELETE', 'SALES', 'Delete Sale Detail', 7),

  ('REPORT_TOP_CUSTOMERS',    'REPORTS', 'Top Customers',         1),
  ('REPORT_PRODUCT_MASTER',   'REPORTS', 'Product Master List',   2),
  ('REPORT_TOP_PRODUCTS',     'REPORTS', 'Top Products',          3),
  ('REPORT_ACTIVE_EMPLOYEES', 'REPORTS', 'Active Employees',      4),
  ('REPORT_ALL_EMPLOYEES',    'REPORTS', 'All Employees',         5),
  ('REPORT_EMP_JOB_HISTORY',  'REPORTS', 'Employee Job History',  6),
  ('REPORT_TOP_SALES',        'REPORTS', 'Top Sales',             7)
ON CONFLICT (right_code) DO UPDATE
  SET module_code = EXCLUDED.module_code, label = EXCLUDED.label, sort_order = EXCLUDED.sort_order;


-- ---------------------------------------------------------------------
-- 2. Accounts and ticked rights
-- ---------------------------------------------------------------------
-- user_id stays empty for someone an Admin added who has not signed in yet;
-- it is filled in when they first sign in with that e-mail.
CREATE TABLE IF NOT EXISTS app_user (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id        UUID UNIQUE REFERENCES auth.users (id) ON DELETE SET NULL,
  email          VARCHAR(254) NOT NULL,
  first_name     VARCHAR(40) NOT NULL DEFAULT '',
  last_name      VARCHAR(40) NOT NULL DEFAULT '',
  role           VARCHAR(12) NOT NULL DEFAULT 'user' REFERENCES user_role,
  account_status VARCHAR(8)  NOT NULL DEFAULT 'pending'
                 CHECK (account_status IN ('pending', 'approved')),
  is_blocked     BOOLEAN NOT NULL DEFAULT false,
  is_deleted     BOOLEAN NOT NULL DEFAULT false,
  stamp          VARCHAR(60)
);
CREATE UNIQUE INDEX IF NOT EXISTS app_user_email_uq ON app_user (lower(email));

-- right_code is either a module code (the module's own checkbox) or an
-- app_right code. Unticking soft-deletes the row; ticking again restores it.
CREATE TABLE IF NOT EXISTS user_permission (
  app_user_id BIGINT NOT NULL REFERENCES app_user (id),
  right_code  VARCHAR(40) NOT NULL,
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(60),
  PRIMARY KEY (app_user_id, right_code)
);

-- Stamp, audit_log and no-hard-delete triggers (functions from HopeDB_audit.sql)
DROP TRIGGER IF EXISTS app_user_biu_stamp        ON app_user;
DROP TRIGGER IF EXISTS app_user_aiu_audit        ON app_user;
DROP TRIGGER IF EXISTS app_user_bd_block         ON app_user;
DROP TRIGGER IF EXISTS app_user_bt_block         ON app_user;
DROP TRIGGER IF EXISTS user_permission_biu_stamp ON user_permission;
DROP TRIGGER IF EXISTS user_permission_aiu_audit ON user_permission;
DROP TRIGGER IF EXISTS user_permission_bd_block  ON user_permission;
DROP TRIGGER IF EXISTS user_permission_bt_block  ON user_permission;

CREATE TRIGGER app_user_biu_stamp BEFORE INSERT OR UPDATE ON app_user
  FOR EACH ROW EXECUTE FUNCTION trg_set_stamp();
CREATE TRIGGER app_user_aiu_audit AFTER INSERT OR UPDATE ON app_user
  FOR EACH ROW EXECUTE FUNCTION trg_audit_log('id');
CREATE TRIGGER app_user_bd_block BEFORE DELETE ON app_user
  FOR EACH ROW EXECUTE FUNCTION trg_block_hard_delete();
CREATE TRIGGER app_user_bt_block BEFORE TRUNCATE ON app_user
  FOR EACH STATEMENT EXECUTE FUNCTION trg_block_hard_delete();

CREATE TRIGGER user_permission_biu_stamp BEFORE INSERT OR UPDATE ON user_permission
  FOR EACH ROW EXECUTE FUNCTION trg_set_stamp();
CREATE TRIGGER user_permission_aiu_audit AFTER INSERT OR UPDATE ON user_permission
  FOR EACH ROW EXECUTE FUNCTION trg_audit_log('app_user_id', 'right_code');
CREATE TRIGGER user_permission_bd_block BEFORE DELETE ON user_permission
  FOR EACH ROW EXECUTE FUNCTION trg_block_hard_delete();
CREATE TRIGGER user_permission_bt_block BEFORE TRUNCATE ON user_permission
  FOR EACH STATEMENT EXECUTE FUNCTION trg_block_hard_delete();

-- The audit triggers must still write to audit_log when it has RLS on.
ALTER FUNCTION trg_audit_log() SECURITY DEFINER SET search_path = public;


-- ---------------------------------------------------------------------
-- 3. Never lose the last Superadmin (S1-DEV-06)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_guard_last_superadmin() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF OLD.role = 'superadmin' AND OLD.account_status = 'approved'
     AND NOT OLD.is_blocked AND NOT OLD.is_deleted
     AND (NEW.role <> 'superadmin' OR NEW.account_status <> 'approved'
          OR NEW.is_blocked OR NEW.is_deleted)
     AND NOT EXISTS (
       SELECT 1 FROM app_user u
        WHERE u.id <> OLD.id AND u.role = 'superadmin' AND u.account_status = 'approved'
          AND NOT u.is_blocked AND NOT u.is_deleted)
  THEN
    RAISE EXCEPTION 'This is the last active Superadmin. Make another user Superadmin first.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS app_user_b0_guard ON app_user;
CREATE TRIGGER app_user_b0_guard BEFORE UPDATE ON app_user
  FOR EACH ROW EXECUTE FUNCTION trg_guard_last_superadmin();


-- ---------------------------------------------------------------------
-- 4. New Supabase sign-ups (S1-DEV-02)
-- ---------------------------------------------------------------------
-- A brand-new sign-up becomes a pending User that a Superadmin must approve.
-- If an Admin already added this e-mail (or it was seeded below), the
-- sign-in is linked to that row and keeps its role and approval.
CREATE OR REPLACE FUNCTION handle_new_auth_user() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_id BIGINT;
BEGIN
  PERFORM set_config('app.username', NEW.email, true);   -- stamp: "CREATED their@email ..."

  SELECT id INTO v_id FROM app_user
   WHERE lower(email) = lower(NEW.email) AND user_id IS NULL AND NOT is_deleted
   FOR UPDATE;

  IF v_id IS NOT NULL THEN
    UPDATE app_user SET user_id = NEW.id WHERE id = v_id;
  ELSE
    INSERT INTO app_user (user_id, email, first_name, last_name)
    VALUES (NEW.id, NEW.email,
            left(btrim(coalesce(NEW.raw_user_meta_data ->> 'first_name', '')), 40),
            left(btrim(coalesce(NEW.raw_user_meta_data ->> 'last_name', '')), 40))
    ON CONFLICT ((lower(email))) DO NOTHING;
  END IF;

  PERFORM set_config('app.username', '', true);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_auth_user();


-- ---------------------------------------------------------------------
-- 5. Access helpers (used by the pages and by later modules' rules)
-- ---------------------------------------------------------------------
-- Role of the signed-in user, or NULL if unknown, pending, blocked or deleted.
CREATE OR REPLACE FUNCTION app_role() RETURNS TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT u.role FROM app_user u
   WHERE u.user_id = auth.uid() AND u.account_status = 'approved'
     AND NOT u.is_blocked AND NOT u.is_deleted;
$$;

CREATE OR REPLACE FUNCTION is_admin() RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce(app_role() IN ('admin', 'superadmin'), false);
$$;

CREATE OR REPLACE FUNCTION is_superadmin() RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce(app_role() = 'superadmin', false);
$$;

-- Codes a User may use: module boxes that are ticked, and ticked rights
-- whose module box is also ticked. Admins and Superadmins get everything.
CREATE OR REPLACE FUNCTION app_right_codes() RETURNS TEXT[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  WITH me AS (
    SELECT u.id, u.role FROM app_user u
     WHERE u.user_id = auth.uid() AND u.account_status = 'approved'
       AND NOT u.is_blocked AND NOT u.is_deleted
  ), ticked AS (
    SELECT p.right_code FROM user_permission p JOIN me ON p.app_user_id = me.id
     WHERE NOT p.is_deleted
  )
  SELECT coalesce(array_agg(code ORDER BY code), '{}') FROM (
    SELECT m.module_code AS code FROM app_module m, me
     WHERE me.role IN ('admin', 'superadmin')
        OR m.module_code IN (SELECT right_code FROM ticked)
    UNION
    SELECT r.right_code FROM app_right r, me
     WHERE me.role IN ('admin', 'superadmin')
        OR (r.right_code IN (SELECT right_code FROM ticked)
            AND r.module_code IN (SELECT right_code FROM ticked))
  ) codes;
$$;

CREATE OR REPLACE FUNCTION has_right(p_code TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT is_admin() OR upper(p_code) = ANY (app_right_codes());
$$;

-- A module opens when its own box is ticked (always, for Admins).
CREATE OR REPLACE FUNCTION can_view(p_module TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT is_admin() OR upper(p_module) = ANY (app_right_codes());
$$;

-- Everything a page needs to know about the signed-in user, in one call.
-- status: approved | pending | blocked | unknown (no account row)
CREATE OR REPLACE FUNCTION my_access() RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE
    WHEN u.id IS NULL THEN json_build_object('status', 'unknown', 'role', NULL, 'codes', '[]'::json)
    ELSE json_build_object(
      'id',         u.id,
      'email',      u.email,
      'first_name', u.first_name,
      'last_name',  u.last_name,
      'status',     CASE WHEN u.is_blocked THEN 'blocked' ELSE u.account_status END,
      'role',       app_role(),
      'codes',      to_json(app_right_codes()))
  END
  FROM (SELECT 1) one
  LEFT JOIN app_user u ON u.user_id = auth.uid() AND NOT u.is_deleted;
$$;

-- Live numbers for the dashboard cards; NULL for modules the user cannot open.
CREATE OR REPLACE FUNCTION dashboard_stats() RETURNS JSON
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  RETURN json_build_object(
    'customers', CASE WHEN can_view('CUSTOMER') THEN (SELECT count(*) FROM customer WHERE NOT is_deleted) END,
    'products',  CASE WHEN can_view('PRODUCT')  THEN (SELECT count(*) FROM product  WHERE NOT is_deleted) END,
    'employees', CASE WHEN can_view('HR')       THEN (SELECT count(*) FROM employee WHERE NOT is_deleted AND sepdate IS NULL) END,
    'sales',     CASE WHEN can_view('SALES')    THEN (SELECT count(*) FROM sales    WHERE NOT is_deleted) END);
END;
$$;


-- ---------------------------------------------------------------------
-- 6. User Management actions (S1-DEV-05, 06, 07)
-- ---------------------------------------------------------------------
-- Admins manage Users only; a Superadmin manages everyone. Nobody blocks
-- or changes the role of their own account.
CREATE OR REPLACE FUNCTION assert_can_manage(p_id BIGINT) RETURNS app_user
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_target app_user;
BEGIN
  IF NOT is_admin() THEN
    RAISE EXCEPTION 'Only an Admin can manage users.' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_target FROM app_user WHERE id = p_id AND NOT is_deleted;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found.' USING ERRCODE = 'P0002';
  END IF;
  IF NOT is_superadmin() AND v_target.role <> 'user' THEN
    RAISE EXCEPTION 'Admins can manage Users only.' USING ERRCODE = '42501';
  END IF;
  RETURN v_target;
END;
$$;

CREATE OR REPLACE FUNCTION admin_add_user(p_email TEXT, p_first_name TEXT, p_last_name TEXT,
                                          p_role TEXT DEFAULT 'user') RETURNS BIGINT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_email TEXT := lower(btrim(p_email));
  v_role  TEXT := lower(coalesce(p_role, 'user'));
  v_id    BIGINT;
BEGIN
  IF NOT is_admin() THEN
    RAISE EXCEPTION 'Only an Admin can add users.' USING ERRCODE = '42501';
  END IF;
  IF v_role <> 'user' AND NOT is_superadmin() THEN
    RAISE EXCEPTION 'Only a Superadmin can add an Admin or Superadmin.' USING ERRCODE = '42501';
  END IF;
  IF v_role NOT IN (SELECT role_code FROM user_role) THEN
    RAISE EXCEPTION 'Unknown role %.', v_role;
  END IF;
  IF v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
    RAISE EXCEPTION 'Enter a valid e-mail address.';
  END IF;
  IF btrim(coalesce(p_first_name, '')) = '' OR btrim(coalesce(p_last_name, '')) = '' THEN
    RAISE EXCEPTION 'First and last name are required.';
  END IF;
  IF EXISTS (SELECT 1 FROM app_user WHERE lower(email) = v_email) THEN
    RAISE EXCEPTION 'An account with this e-mail already exists.' USING ERRCODE = '23505';
  END IF;

  -- If they already have a Supabase sign-in (but no account row), link it.
  INSERT INTO app_user (user_id, email, first_name, last_name, role, account_status)
  VALUES ((SELECT id FROM auth.users WHERE lower(email) = v_email LIMIT 1),
          v_email, left(btrim(p_first_name), 40), left(btrim(p_last_name), 40), v_role, 'approved')
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_update_user(p_id BIGINT, p_first_name TEXT, p_last_name TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF p_id IS DISTINCT FROM (SELECT id FROM app_user WHERE user_id = auth.uid()) THEN
    PERFORM assert_can_manage(p_id);
  END IF;
  IF btrim(coalesce(p_first_name, '')) = '' OR btrim(coalesce(p_last_name, '')) = '' THEN
    RAISE EXCEPTION 'First and last name are required.';
  END IF;
  UPDATE app_user
     SET first_name = left(btrim(p_first_name), 40), last_name = left(btrim(p_last_name), 40)
   WHERE id = p_id AND NOT is_deleted;
END;
$$;

CREATE OR REPLACE FUNCTION admin_set_blocked(p_id BIGINT, p_blocked BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_can_manage(p_id);
  IF p_id = (SELECT id FROM app_user WHERE user_id = auth.uid()) THEN
    RAISE EXCEPTION 'You cannot block your own account.' USING ERRCODE = '42501';
  END IF;
  UPDATE app_user SET is_blocked = p_blocked WHERE id = p_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_set_user_deleted(p_id BIGINT, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_target app_user;
BEGIN
  IF NOT is_admin() THEN
    RAISE EXCEPTION 'Only an Admin can manage users.' USING ERRCODE = '42501';
  END IF;
  IF p_deleted IS NULL THEN
    RAISE EXCEPTION 'Delete status is required.';
  END IF;

  SELECT * INTO v_target FROM app_user WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found.' USING ERRCODE = 'P0002';
  END IF;
  IF v_target.user_id = auth.uid() THEN
    RAISE EXCEPTION 'You cannot delete or restore your own account.' USING ERRCODE = '42501';
  END IF;
  IF NOT is_superadmin() AND v_target.role <> 'user' THEN
    RAISE EXCEPTION 'Admins can manage Users only.' USING ERRCODE = '42501';
  END IF;

  UPDATE app_user SET is_deleted = p_deleted
   WHERE id = p_id AND is_deleted IS DISTINCT FROM p_deleted;
END;
$$;

CREATE OR REPLACE FUNCTION superadmin_approve_user(p_id BIGINT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT is_superadmin() THEN
    RAISE EXCEPTION 'Only a Superadmin can approve accounts.' USING ERRCODE = '42501';
  END IF;
  UPDATE app_user SET account_status = 'approved'
   WHERE id = p_id AND NOT is_deleted AND account_status = 'pending';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This account is not waiting for approval.';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION superadmin_set_role(p_id BIGINT, p_role TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT is_superadmin() THEN
    RAISE EXCEPTION 'Only a Superadmin can change roles.' USING ERRCODE = '42501';
  END IF;
  IF p_id = (SELECT id FROM app_user WHERE user_id = auth.uid()) THEN
    RAISE EXCEPTION 'You cannot change your own role.' USING ERRCODE = '42501';
  END IF;
  IF lower(p_role) NOT IN (SELECT role_code FROM user_role) THEN
    RAISE EXCEPTION 'Unknown role %.', p_role;
  END IF;
  UPDATE app_user SET role = lower(p_role) WHERE id = p_id AND NOT is_deleted;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found.' USING ERRCODE = 'P0002';
  END IF;
END;
$$;

-- Replaces a User's ticked boxes with p_codes (module codes and right codes).
-- Rights under a module whose box is not ticked are dropped. Each tick and
-- untick becomes one audit_log row (CREATED / DELETED / RESTORED).
CREATE OR REPLACE FUNCTION admin_set_rights(p_id BIGINT, p_codes TEXT[]) RETURNS INT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_target  app_user;
  v_codes   TEXT[];
  v_bad     TEXT;
  v_changed INT := 0;
  v_n       INT;
BEGIN
  v_target := assert_can_manage(p_id);
  IF v_target.role <> 'user' THEN
    RAISE EXCEPTION 'Admins and Superadmins already have every right.';
  END IF;

  SELECT array_agg(DISTINCT upper(btrim(c))) INTO v_codes
    FROM unnest(coalesce(p_codes, '{}')) AS c WHERE btrim(c) <> '';
  v_codes := coalesce(v_codes, '{}');

  SELECT c INTO v_bad FROM unnest(v_codes) AS c
   WHERE c NOT IN (SELECT module_code FROM app_module)
     AND c NOT IN (SELECT right_code FROM app_right)
   LIMIT 1;
  IF v_bad IS NOT NULL THEN
    RAISE EXCEPTION 'Unknown right %.', v_bad;
  END IF;

  -- keep a right only if its module box is ticked too
  SELECT coalesce(array_agg(c), '{}') INTO v_codes FROM unnest(v_codes) AS c
   WHERE c IN (SELECT module_code FROM app_module)
      OR (SELECT r.module_code FROM app_right r WHERE r.right_code = c) = ANY (v_codes);

  UPDATE user_permission SET is_deleted = true
   WHERE app_user_id = p_id AND NOT is_deleted AND NOT (right_code = ANY (v_codes));
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_changed := v_changed + v_n;

  UPDATE user_permission SET is_deleted = false
   WHERE app_user_id = p_id AND is_deleted AND right_code = ANY (v_codes);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_changed := v_changed + v_n;

  INSERT INTO user_permission (app_user_id, right_code)
  SELECT p_id, c FROM unnest(v_codes) AS c
   WHERE NOT EXISTS (SELECT 1 FROM user_permission p WHERE p.app_user_id = p_id AND p.right_code = c);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_changed := v_changed + v_n;

  RETURN v_changed;   -- number of boxes that changed
END;
$$;


-- ---------------------------------------------------------------------
-- 7. Row-level security and grants
-- ---------------------------------------------------------------------
ALTER TABLE app_user        ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_permission ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_role       ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_module      ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_right       ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS app_user_select        ON app_user;
DROP POLICY IF EXISTS user_permission_select ON user_permission;
DROP POLICY IF EXISTS user_role_select       ON user_role;
DROP POLICY IF EXISTS app_module_select      ON app_module;
DROP POLICY IF EXISTS app_right_select       ON app_right;

-- You see yourself; an Admin also sees Users and Admins; a Superadmin sees all.
CREATE POLICY app_user_select ON app_user FOR SELECT TO authenticated
  USING (user_id = auth.uid()
         OR is_superadmin()
         OR (is_admin() AND role IN ('user', 'admin')));

CREATE POLICY user_permission_select ON user_permission FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM app_user u
                  WHERE u.id = user_permission.app_user_id
                    AND (u.user_id = auth.uid()
                         OR is_superadmin()
                         OR (is_admin() AND u.role = 'user'))));

CREATE POLICY user_role_select  ON user_role  FOR SELECT TO authenticated USING (true);
CREATE POLICY app_module_select ON app_module FOR SELECT TO authenticated USING (true);
CREATE POLICY app_right_select  ON app_right  FOR SELECT TO authenticated USING (true);

-- Read through the policies above; every change goes through the functions.
REVOKE ALL ON app_user, user_permission, user_role, app_module, app_right FROM anon, authenticated;
GRANT SELECT ON app_user, user_permission, user_role, app_module, app_right TO authenticated;

-- audit_log: readable by Superadmins only (viewer comes in Sprint 4).
ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS audit_log_select ON audit_log;
CREATE POLICY audit_log_select ON audit_log FOR SELECT TO authenticated USING (is_superadmin());
REVOKE ALL ON audit_log FROM anon, authenticated;
GRANT SELECT ON audit_log TO authenticated;

-- Functions: only signed-in users may call them; the checks inside decide.
REVOKE ALL ON FUNCTION
  app_role(), is_admin(), is_superadmin(), app_right_codes(), has_right(TEXT), can_view(TEXT),
  my_access(), dashboard_stats(), assert_can_manage(BIGINT),
  admin_add_user(TEXT, TEXT, TEXT, TEXT), admin_update_user(BIGINT, TEXT, TEXT),
  admin_set_blocked(BIGINT, BOOLEAN), admin_set_user_deleted(BIGINT, BOOLEAN),
  superadmin_approve_user(BIGINT),
  superadmin_set_role(BIGINT, TEXT), admin_set_rights(BIGINT, TEXT[]),
  handle_new_auth_user(), trg_guard_last_superadmin()
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  app_role(), is_admin(), is_superadmin(), app_right_codes(), has_right(TEXT), can_view(TEXT),
  my_access(), dashboard_stats(),
  admin_add_user(TEXT, TEXT, TEXT, TEXT), admin_update_user(BIGINT, TEXT, TEXT),
  admin_set_blocked(BIGINT, BOOLEAN), admin_set_user_deleted(BIGINT, BOOLEAN),
  superadmin_approve_user(BIGINT),
  superadmin_set_role(BIGINT, TEXT), admin_set_rights(BIGINT, TEXT[])
TO authenticated;


-- ---------------------------------------------------------------------
-- 8. First Superadmins (S1-DBA-05) - edit the e-mails, then run once
-- ---------------------------------------------------------------------
-- No passwords are stored here. Each member then opens the sign-in page,
-- chooses "Create account" with this e-mail (or "Reset password" if they
-- already signed up), confirms the e-mail, and is signed in as Superadmin.
--
-- INSERT INTO app_user (email, first_name, last_name, role, account_status) VALUES
--   ('member1@example.com', 'First', 'Last', 'superadmin', 'approved'),
--   ('member2@example.com', 'First', 'Last', 'superadmin', 'approved')
-- ON CONFLICT ((lower(email))) DO UPDATE
--   SET role = 'superadmin', account_status = 'approved', is_blocked = false;
