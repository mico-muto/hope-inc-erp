-- =====================================================================
-- Hope, Inc. ERP - base database: HOPE tables, stamps and audit log
--
-- Run FIRST in the Supabase SQL editor (it replaces HopeDB_audit.sql,
-- which was never added to the repository). Safe to run more than once:
-- it only creates what is missing and never deletes data.
--
-- Run order:
--   1. db/sprint0_hope_base.sql        (this file)
--   2. db/sprint1_users_and_rights.sql
--   3. db/sprint2_customers.sql
--   4. db/sprint2_products.sql
--   5. db/sprint3_hr.sql
--   6. db/sprint4_sales.sql
--   7. db/sprint4_reports.sql
--   8. db/seed_sample_data.sql         (optional: the rows from the guide)
--
-- What it adds
--   audit_log                   one row per change to any table (append-only)
--   trg_set_stamp()             fills the stamp column: "EDITED user 2026-10-13 1:01 PM"
--   trg_audit_log(key, ...)     writes audit_log
--   trg_block_hard_delete()     rows are never deleted, only marked is_deleted
--   the 10 HOPE tables          from the ERD (Student Guide 2.1), each with
--                               is_deleted (soft delete) and stamp (2.3)
--   price_on(), v_saleline      derived prices and line totals (2.5)
--   assert_right(), next_code(), suggest_code()   helpers for the module files
--
-- Row-level security is switched on for every HOPE table here with no
-- access at all; each module file then opens exactly what its page needs.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Who is acting, and what day it is in the Philippines
-- ---------------------------------------------------------------------
-- Same definition as db/sprint1_users_and_rights.sql (which replaces it):
-- through Supabase every request runs as 'authenticator', so the signed-in
-- user's e-mail comes from the request token.
CREATE OR REPLACE FUNCTION audit_user() RETURNS TEXT
LANGUAGE sql STABLE AS $$
  SELECT COALESCE(
    NULLIF(current_setting('app.username', true), ''),
    NULLIF(current_setting('request.jwt.claims', true), '')::json ->> 'email',
    session_user::text);
$$;

-- The database clock runs on UTC; business dates follow Manila time.
CREATE OR REPLACE FUNCTION local_today() RETURNS DATE
LANGUAGE sql STABLE AS $$
  SELECT (now() AT TIME ZONE 'Asia/Manila')::date;
$$;


-- ---------------------------------------------------------------------
-- 2. Audit log (append-only)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS audit_log (
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name  TEXT        NOT NULL,
  row_key     TEXT,                       -- e.g. 'C-001' or 'T-001|P-002'
  action      VARCHAR(10) NOT NULL,       -- CREATED, EDITED, DELETED, RESTORED
  changed_by  TEXT        NOT NULL,
  changed_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  old_data    JSONB,
  new_data    JSONB
);
CREATE INDEX IF NOT EXISTS audit_log_changed_at_idx ON audit_log (changed_at DESC);
CREATE INDEX IF NOT EXISTS audit_log_row_idx        ON audit_log (table_name, row_key);


-- ---------------------------------------------------------------------
-- 3. Trigger functions
-- ---------------------------------------------------------------------
-- CREATED on insert; on update DELETED / RESTORED when is_deleted flips,
-- otherwise EDITED. An update that changes nothing keeps the old stamp.
-- The user part is shortened if the stamp column is too narrow for it.
CREATE OR REPLACE FUNCTION trg_set_stamp() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
  v_action TEXT;
  v_user   TEXT := coalesce(audit_user(), 'system');
  v_when   TEXT := to_char(now() AT TIME ZONE 'Asia/Manila', 'YYYY-MM-DD FMHH12:MI AM');
  v_max    INT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_action := 'CREATED';
  ELSE
    IF (to_jsonb(NEW) - 'stamp') = (to_jsonb(OLD) - 'stamp') THEN
      NEW.stamp := OLD.stamp;
      RETURN NEW;
    END IF;
    v_action := CASE
      WHEN NOT OLD.is_deleted AND NEW.is_deleted THEN 'DELETED'
      WHEN OLD.is_deleted AND NOT NEW.is_deleted THEN 'RESTORED'
      ELSE 'EDITED' END;
  END IF;

  SELECT a.atttypmod - 4 INTO v_max
    FROM pg_attribute a
   WHERE a.attrelid = TG_RELID AND a.attname = 'stamp' AND a.atttypmod > 4;
  IF v_max IS NOT NULL THEN
    v_user := left(v_user, greatest(v_max - length(v_action) - length(v_when) - 2, 1));
  END IF;

  NEW.stamp := v_action || ' ' || v_user || ' ' || v_when;
  RETURN NEW;
END;
$$;

-- AFTER INSERT OR UPDATE ... EXECUTE FUNCTION trg_audit_log('key_col', ...)
-- The arguments name the primary-key columns, joined with '|' in row_key.
CREATE OR REPLACE FUNCTION trg_audit_log() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_new    JSONB := to_jsonb(NEW);
  v_old    JSONB := CASE WHEN TG_OP = 'UPDATE' THEN to_jsonb(OLD) END;
  v_key    TEXT;
  v_action TEXT;
BEGIN
  IF TG_OP = 'UPDATE' AND (v_new - 'stamp') = (v_old - 'stamp') THEN
    RETURN NULL;                                   -- nothing changed
  END IF;

  SELECT string_agg(coalesce(v_new ->> k, ''), '|' ORDER BY i) INTO v_key
    FROM unnest(TG_ARGV) WITH ORDINALITY AS a(k, i);

  v_action := CASE
    WHEN TG_OP = 'INSERT' THEN 'CREATED'
    WHEN NOT (v_old ->> 'is_deleted')::boolean AND (v_new ->> 'is_deleted')::boolean THEN 'DELETED'
    WHEN (v_old ->> 'is_deleted')::boolean AND NOT (v_new ->> 'is_deleted')::boolean THEN 'RESTORED'
    ELSE 'EDITED' END;

  INSERT INTO audit_log (table_name, row_key, action, changed_by, old_data, new_data)
  VALUES (TG_TABLE_NAME, v_key, v_action, coalesce(audit_user(), 'system'), v_old, v_new);
  RETURN NULL;
END;
$$;

-- BEFORE DELETE (row) and BEFORE TRUNCATE (statement). A DBA cleaning up
-- test data can run  SET app.allow_hard_delete = 'on';  in the SQL editor.
CREATE OR REPLACE FUNCTION trg_block_hard_delete() RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
  IF current_setting('app.allow_hard_delete', true) = 'on' THEN
    RETURN OLD;
  END IF;
  RAISE EXCEPTION 'Rows in % are never deleted. Use Delete in the app (it marks the row Inactive).', TG_TABLE_NAME
    USING ERRCODE = '42501';
END;
$$;

-- audit_log rows can never be changed (or deleted, see the triggers below).
CREATE OR REPLACE FUNCTION trg_block_update() RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Rows in % cannot be changed.', TG_TABLE_NAME USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS audit_log_bu_block ON audit_log;
DROP TRIGGER IF EXISTS audit_log_bd_block ON audit_log;
DROP TRIGGER IF EXISTS audit_log_bt_block ON audit_log;
CREATE TRIGGER audit_log_bu_block BEFORE UPDATE ON audit_log
  FOR EACH ROW EXECUTE FUNCTION trg_block_update();
CREATE TRIGGER audit_log_bd_block BEFORE DELETE ON audit_log
  FOR EACH ROW EXECUTE FUNCTION trg_block_hard_delete();
CREATE TRIGGER audit_log_bt_block BEFORE TRUNCATE ON audit_log
  FOR EACH STATEMENT EXECUTE FUNCTION trg_block_hard_delete();

-- (Re)creates the stamp, audit and no-hard-delete triggers of one table:
--   <table>_biu_stamp, <table>_aiu_audit, <table>_bd_block, <table>_bt_block
CREATE OR REPLACE FUNCTION hope_attach_triggers(p_table REGCLASS, VARIADIC p_keys TEXT[]) RETURNS VOID
LANGUAGE plpgsql AS $$
DECLARE
  t TEXT := (SELECT c.relname FROM pg_class c WHERE c.oid = p_table);
BEGIN
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', t || '_biu_stamp', p_table);
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', t || '_aiu_audit', p_table);
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', t || '_bd_block',  p_table);
  EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', t || '_bt_block',  p_table);
  EXECUTE format('CREATE TRIGGER %I BEFORE INSERT OR UPDATE ON %s FOR EACH ROW EXECUTE FUNCTION trg_set_stamp()',
                 t || '_biu_stamp', p_table);
  EXECUTE format('CREATE TRIGGER %I AFTER INSERT OR UPDATE ON %s FOR EACH ROW EXECUTE FUNCTION trg_audit_log(%s)',
                 t || '_aiu_audit', p_table,
                 (SELECT string_agg(quote_literal(k), ', ') FROM unnest(p_keys) AS k));
  EXECUTE format('CREATE TRIGGER %I BEFORE DELETE ON %s FOR EACH ROW EXECUTE FUNCTION trg_block_hard_delete()',
                 t || '_bd_block', p_table);
  EXECUTE format('CREATE TRIGGER %I BEFORE TRUNCATE ON %s FOR EACH STATEMENT EXECUTE FUNCTION trg_block_hard_delete()',
                 t || '_bt_block', p_table);
END;
$$;


-- ---------------------------------------------------------------------
-- 4. HOPE tables (Student Guide 2.1 and 2.2)
-- ---------------------------------------------------------------------
-- Names are the ERD's, in lower case. Derived values (sale totals, current
-- prices) are never stored; see price_on() and v_saleline below.
CREATE TABLE IF NOT EXISTS customer (
  custno      VARCHAR(10)  PRIMARY KEY,               -- 'C-001'
  custname    VARCHAR(100) NOT NULL,
  address     VARCHAR(200),
  payterms    VARCHAR(20),                            -- 'Net 30', 'COD', 'Prepaid'
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS product (
  prodcode    VARCHAR(10)  PRIMARY KEY,               -- 'P-001'
  description VARCHAR(100) NOT NULL,
  unit        VARCHAR(20)  NOT NULL,                  -- 'pcs', 'can', 'pair', 'meter'
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS pricehist (
  prodcode    VARCHAR(10)   NOT NULL REFERENCES product (prodcode),
  effdate     DATE          NOT NULL,                 -- price applies from this day on
  unitprice   NUMERIC(12,2) NOT NULL CHECK (unitprice >= 0),
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80),
  PRIMARY KEY (prodcode, effdate)
);

CREATE TABLE IF NOT EXISTS job (
  jobcode     VARCHAR(10)  PRIMARY KEY,               -- 'J-001'
  jobdesc     VARCHAR(100) NOT NULL,
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS department (
  deptcode    VARCHAR(10)  PRIMARY KEY,               -- 'D-001'
  deptname    VARCHAR(100) NOT NULL,
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS employee (
  empno       VARCHAR(10) PRIMARY KEY,                -- 'E-001'
  lastname    VARCHAR(50) NOT NULL,
  firstname   VARCHAR(50) NOT NULL,
  gender      CHAR(1)     CHECK (gender IN ('M', 'F')),
  birthdate   DATE,
  hiredate    DATE        NOT NULL,
  sepdate     DATE,                                   -- left the company (not the same as is_deleted)
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80),
  CONSTRAINT employee_sep_after_hire   CHECK (sepdate IS NULL OR sepdate >= hiredate),
  CONSTRAINT employee_born_before_hire CHECK (birthdate IS NULL OR birthdate < hiredate)
);

CREATE TABLE IF NOT EXISTS jobhistory (
  empno       VARCHAR(10)   NOT NULL REFERENCES employee (empno),
  jobcode     VARCHAR(10)   NOT NULL REFERENCES job (jobcode),
  effdate     DATE          NOT NULL,
  salary      NUMERIC(12,2) NOT NULL CHECK (salary >= 0),
  deptcode    VARCHAR(10)   NOT NULL REFERENCES department (deptcode),
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80),
  PRIMARY KEY (empno, jobcode, effdate)
);

CREATE TABLE IF NOT EXISTS sales (
  transno     VARCHAR(10) PRIMARY KEY,                -- 'T-001', numbered by the system
  salesdate   DATE        NOT NULL,
  custno      VARCHAR(10) NOT NULL REFERENCES customer (custno),
  empno       VARCHAR(10) NOT NULL REFERENCES employee (empno),
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS salesdetail (
  transno     VARCHAR(10)   NOT NULL REFERENCES sales (transno),
  prodcode    VARCHAR(10)   NOT NULL REFERENCES product (prodcode),
  quantity    NUMERIC(10,2) NOT NULL CHECK (quantity > 0),
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80),
  PRIMARY KEY (transno, prodcode)
);

CREATE TABLE IF NOT EXISTS payment (
  orno        VARCHAR(12)   PRIMARY KEY,              -- official receipt no., 'OR-0001'
  paydate     DATE          NOT NULL,
  amount      NUMERIC(12,2) NOT NULL CHECK (amount > 0),
  transno     VARCHAR(10)   NOT NULL REFERENCES sales (transno),
  is_deleted  BOOLEAN NOT NULL DEFAULT false,
  stamp       VARCHAR(80)
);

-- Indexes for the foreign keys that are not the first column of a primary key
CREATE INDEX IF NOT EXISTS jobhistory_jobcode_idx  ON jobhistory (jobcode);
CREATE INDEX IF NOT EXISTS jobhistory_deptcode_idx ON jobhistory (deptcode);
CREATE INDEX IF NOT EXISTS sales_custno_idx        ON sales (custno);
CREATE INDEX IF NOT EXISTS sales_empno_idx         ON sales (empno);
CREATE INDEX IF NOT EXISTS sales_salesdate_idx     ON sales (salesdate);
CREATE INDEX IF NOT EXISTS salesdetail_prodcode_idx ON salesdetail (prodcode);
CREATE INDEX IF NOT EXISTS payment_transno_idx     ON payment (transno);

SELECT hope_attach_triggers('customer',    'custno');
SELECT hope_attach_triggers('product',     'prodcode');
SELECT hope_attach_triggers('pricehist',   'prodcode', 'effdate');
SELECT hope_attach_triggers('job',         'jobcode');
SELECT hope_attach_triggers('department',  'deptcode');
SELECT hope_attach_triggers('employee',    'empno');
SELECT hope_attach_triggers('jobhistory',  'empno', 'jobcode', 'effdate');
SELECT hope_attach_triggers('sales',       'transno');
SELECT hope_attach_triggers('salesdetail', 'transno', 'prodcode');
SELECT hope_attach_triggers('payment',     'orno');

-- Closed by default (Supabase otherwise lets anyone with the public key in);
-- the module files grant SELECT and add the row-level policies. A table that
-- already has policies keeps its grants, so re-running this file is harmless.
DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['customer', 'product', 'pricehist', 'job', 'department', 'employee',
                           'jobhistory', 'sales', 'salesdetail', 'payment', 'audit_log'] LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = t) THEN
      EXECUTE format('REVOKE ALL ON %I FROM anon, authenticated', t);
    END IF;
  END LOOP;
END;
$$;


-- ---------------------------------------------------------------------
-- 5. Derived data (Student Guide 2.5)
-- ---------------------------------------------------------------------
-- Price of a product on a day: the active price row with the latest
-- effective date that is not after that day (NULL when there is none).
CREATE OR REPLACE FUNCTION price_on(p_prodcode TEXT, p_date DATE) RETURNS NUMERIC
LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT ph.unitprice
    FROM pricehist ph
   WHERE ph.prodcode = p_prodcode AND ph.effdate <= p_date AND NOT ph.is_deleted
   ORDER BY ph.effdate DESC
   LIMIT 1;
$$;

-- One row per active line of an active sale, priced as of the sale date.
-- A deleted sale has no lines here, so its total is 0.00 (guide 3.6).
CREATE OR REPLACE VIEW v_saleline WITH (security_invoker = true) AS
SELECT s.transno, s.salesdate, s.custno, s.empno,
       d.prodcode, d.quantity, p.unitprice,
       round(d.quantity * coalesce(p.unitprice, 0), 2) AS linetotal
  FROM sales s
  JOIN salesdetail d ON d.transno = s.transno AND NOT d.is_deleted
  LEFT JOIN LATERAL (
    SELECT ph.unitprice
      FROM pricehist ph
     WHERE ph.prodcode = d.prodcode AND ph.effdate <= s.salesdate AND NOT ph.is_deleted
     ORDER BY ph.effdate DESC
     LIMIT 1) p ON true
 WHERE NOT s.is_deleted;

REVOKE ALL ON v_saleline FROM anon, authenticated;


-- ---------------------------------------------------------------------
-- 6. Helpers for the module files
-- ---------------------------------------------------------------------
-- Stops the calling function unless the signed-in user may open p_module
-- and (when given) holds p_right. Admins and Superadmins hold every right.
-- (can_view and has_right come from db/sprint1_users_and_rights.sql.)
CREATE OR REPLACE FUNCTION assert_right(p_module TEXT, p_right TEXT DEFAULT NULL) RETURNS VOID
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT coalesce(can_view(p_module), false)
     OR (p_right IS NOT NULL AND NOT coalesce(has_right(p_right), false)) THEN
    RAISE EXCEPTION 'You do not have the right to do this. Ask an Admin.' USING ERRCODE = '42501';
  END IF;
END;
$$;

-- Next code such as 'P-006': the highest number used so far (deleted rows
-- included) plus one. The lock makes two people adding at the same moment
-- take turns, so they never get the same code.
CREATE OR REPLACE FUNCTION next_code(p_table REGCLASS, p_column TEXT, p_prefix TEXT, p_width INT DEFAULT 3)
RETURNS TEXT
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_last BIGINT;
  v_next TEXT;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext(p_table::text || '.' || p_column));
  EXECUTE format('SELECT max(substring(%1$I FROM %2$L)::bigint) FROM %3$s WHERE %1$I ~ %4$L',
                 p_column, '^' || p_prefix || '([0-9]+)$', p_table, '^' || p_prefix || '[0-9]+$')
     INTO v_last;
  v_next := (coalesce(v_last, 0) + 1)::text;
  RETURN p_prefix || CASE WHEN length(v_next) < p_width THEN lpad(v_next, p_width, '0') ELSE v_next END;
END;
$$;

-- The code the next Add will get, shown in the Add forms (not reserved).
CREATE OR REPLACE FUNCTION suggest_code(p_entity TEXT) RETURNS TEXT
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  CASE lower(coalesce(p_entity, ''))
    WHEN 'customer'   THEN PERFORM assert_right('CUSTOMER'); RETURN next_code('customer',   'custno',   'C-');
    WHEN 'product'    THEN PERFORM assert_right('PRODUCT');  RETURN next_code('product',    'prodcode', 'P-');
    WHEN 'job'        THEN PERFORM assert_right('HR');       RETURN next_code('job',        'jobcode',  'J-');
    WHEN 'department' THEN PERFORM assert_right('HR');       RETURN next_code('department', 'deptcode', 'D-');
    WHEN 'employee'   THEN PERFORM assert_right('HR');       RETURN next_code('employee',   'empno',    'E-');
    WHEN 'sale'       THEN PERFORM assert_right('SALES');    RETURN next_code('sales',      'transno',  'T-');
    WHEN 'payment'    THEN PERFORM assert_right('SALES');    RETURN next_code('payment',    'orno',     'OR-', 4);
    ELSE RAISE EXCEPTION 'Unknown record type %.', p_entity;
  END CASE;
END;
$$;


-- ---------------------------------------------------------------------
-- 7. Function grants: only suggest_code() is called by the pages
-- ---------------------------------------------------------------------
REVOKE ALL ON FUNCTION
  audit_user(), local_today(), trg_set_stamp(), trg_audit_log(), trg_block_hard_delete(),
  trg_block_update(), hope_attach_triggers(REGCLASS, TEXT[]), price_on(TEXT, DATE),
  assert_right(TEXT, TEXT), next_code(REGCLASS, TEXT, TEXT, INT), suggest_code(TEXT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION suggest_code(TEXT) TO authenticated;
