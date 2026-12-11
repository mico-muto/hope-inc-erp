-- =====================================================================
-- Hope, Inc. ERP - ALL-IN-ONE: module setup + sample data
--
-- HOW TO USE
--   1. Supabase dashboard -> your project -> SQL Editor -> New query.
--   2. Paste this whole file and click Run.
--   3. Refresh the app. Customers, Products, Human Resources, Sales and
--      Reports now show sample records (Reports total: 884.50).
--
-- Requires db/sprint0_hope_base.sql and db/sprint1_users_and_rights.sql to
-- have been run once already (they create the tables, roles and rights).
--
-- Safe to run more than once: existing records are kept, nothing is dropped.
--
-- This file is the following files joined in order. If you change one of
-- them, rebuild this file (or run the changed file on its own):
--   db/sprint2_customers.sql
--   db/sprint2_products.sql
--   db/sprint3_hr.sql
--   db/sprint4_sales.sql
--   db/sprint4_reports.sql
--   db/seed_sample_data.sql
-- =====================================================================

-- #####################################################################
-- ##  sprint2_customers.sql
-- #####################################################################

-- Hope, Inc. ERP - Customer Management (Student Guide section 3.3).
-- Run after HopeDB_audit.sql and db/sprint1_users_and_rights.sql.

CREATE TABLE IF NOT EXISTS customer (
  custno     VARCHAR(10) PRIMARY KEY,
  custname   VARCHAR(100) NOT NULL,
  address    VARCHAR(200),
  payterms   VARCHAR(20),
  is_deleted BOOLEAN NOT NULL DEFAULT false,
  stamp      VARCHAR(80)
);

DROP TRIGGER IF EXISTS customer_biu_stamp ON customer;
DROP TRIGGER IF EXISTS customer_aiu_audit ON customer;
DROP TRIGGER IF EXISTS customer_bd_block ON customer;
DROP TRIGGER IF EXISTS customer_bt_block ON customer;

CREATE TRIGGER customer_biu_stamp BEFORE INSERT OR UPDATE ON customer
  FOR EACH ROW EXECUTE FUNCTION trg_set_stamp();
CREATE TRIGGER customer_aiu_audit AFTER INSERT OR UPDATE ON customer
  FOR EACH ROW EXECUTE FUNCTION trg_audit_log('custno');
CREATE TRIGGER customer_bd_block BEFORE DELETE ON customer
  FOR EACH ROW EXECUTE FUNCTION trg_block_hard_delete();
CREATE TRIGGER customer_bt_block BEFORE TRUNCATE ON customer
  FOR EACH STATEMENT EXECUTE FUNCTION trg_block_hard_delete();

ALTER TABLE customer ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS customer_select ON customer;
CREATE POLICY customer_select ON customer FOR SELECT TO authenticated
  USING (can_view('CUSTOMER') AND (NOT is_deleted OR is_admin()));

REVOKE ALL ON customer FROM anon, authenticated;
GRANT SELECT ON customer TO authenticated;

CREATE OR REPLACE FUNCTION customer_assert_right(p_code TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT can_view('CUSTOMER') OR NOT has_right(p_code) THEN
    RAISE EXCEPTION 'You do not have the right to perform this customer action.' USING ERRCODE = '42501';
  END IF;
END;
$$;

-- Leave p_custno empty to get the next number (C-006 ...). Returns the number.
DROP FUNCTION IF EXISTS customer_add(TEXT, TEXT, TEXT, TEXT);
CREATE OR REPLACE FUNCTION customer_add(
  p_custno TEXT, p_custname TEXT, p_address TEXT DEFAULT NULL, p_payterms TEXT DEFAULT NULL
) RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_custno TEXT := upper(btrim(coalesce(p_custno, '')));
  v_custname TEXT := btrim(coalesce(p_custname, ''));
  v_address TEXT := nullif(btrim(coalesce(p_address, '')), '');
  v_payterms TEXT := nullif(btrim(coalesce(p_payterms, '')), '');
  v_deleted BOOLEAN;
BEGIN
  PERFORM customer_assert_right('CUSTOMER_ADD');
  IF v_custno = '' THEN
    v_custno := next_code('customer', 'custno', 'C-');
  END IF;
  IF length(v_custno) > 10 THEN
    RAISE EXCEPTION 'Customer number must be at most 10 characters.';
  END IF;
  IF v_custname = '' OR length(v_custname) > 100 THEN
    RAISE EXCEPTION 'Customer name is required and must be at most 100 characters.';
  END IF;
  IF length(coalesce(v_address, '')) > 200 OR length(coalesce(v_payterms, '')) > 20 THEN
    RAISE EXCEPTION 'Address must be at most 200 characters and payment terms at most 20 characters.';
  END IF;
  SELECT is_deleted INTO v_deleted FROM customer WHERE custno = v_custno;
  IF FOUND THEN
    RAISE EXCEPTION 'Customer number % is already used%.', v_custno,
      CASE WHEN v_deleted THEN ' by a deleted customer (an Admin can restore it)' ELSE '' END;
  END IF;
  INSERT INTO customer (custno, custname, address, payterms)
  VALUES (v_custno, v_custname, v_address, v_payterms);
  RETURN v_custno;
END;
$$;

CREATE OR REPLACE FUNCTION customer_update(
  p_custno TEXT, p_custname TEXT, p_address TEXT DEFAULT NULL, p_payterms TEXT DEFAULT NULL
) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_custname TEXT := btrim(coalesce(p_custname, ''));
  v_address TEXT := nullif(btrim(coalesce(p_address, '')), '');
  v_payterms TEXT := nullif(btrim(coalesce(p_payterms, '')), '');
BEGIN
  PERFORM customer_assert_right('CUSTOMER_EDIT');
  IF v_custname = '' OR length(v_custname) > 100 THEN
    RAISE EXCEPTION 'Customer name is required and must be at most 100 characters.';
  END IF;
  IF length(coalesce(v_address, '')) > 200 OR length(coalesce(v_payterms, '')) > 20 THEN
    RAISE EXCEPTION 'Address must be at most 200 characters and payment terms at most 20 characters.';
  END IF;
  UPDATE customer
     SET custname = v_custname, address = v_address, payterms = v_payterms
   WHERE custno = btrim(coalesce(p_custno, ''))
     AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer not found.';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION customer_set_deleted(p_custno TEXT, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM customer_assert_right('CUSTOMER_DELETE');
  IF p_deleted IS NULL THEN
    RAISE EXCEPTION 'Choose whether to delete or restore this customer.';
  END IF;
  UPDATE customer
     SET is_deleted = p_deleted
   WHERE custno = btrim(coalesce(p_custno, ''))
     AND is_deleted IS DISTINCT FROM p_deleted
     AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer not found or already in the requested status.';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION customer_assert_right(TEXT), customer_add(TEXT, TEXT, TEXT, TEXT),
  customer_update(TEXT, TEXT, TEXT, TEXT), customer_set_deleted(TEXT, BOOLEAN)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION customer_add(TEXT, TEXT, TEXT, TEXT),
  customer_update(TEXT, TEXT, TEXT, TEXT), customer_set_deleted(TEXT, BOOLEAN)
TO authenticated;


-- #####################################################################
-- ##  sprint2_products.sql
-- #####################################################################

-- Hope, Inc. ERP - Sprint 2: Products and price history.
-- Run after db/sprint0_hope_base.sql and db/sprint1_users_and_rights.sql.

ALTER TABLE product ENABLE ROW LEVEL SECURITY;
ALTER TABLE pricehist ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS product_select ON product;
CREATE POLICY product_select ON product FOR SELECT TO authenticated
  USING (can_view('PRODUCT') AND (NOT is_deleted OR is_admin()));
DROP POLICY IF EXISTS pricehist_select ON pricehist;
CREATE POLICY pricehist_select ON pricehist FOR SELECT TO authenticated
  USING (can_view('PRODUCT') AND (NOT is_deleted OR is_admin()));

REVOKE ALL ON product, pricehist FROM anon, authenticated;
GRANT SELECT ON product, pricehist TO authenticated;

CREATE OR REPLACE FUNCTION product_add(p_prodcode TEXT, p_description TEXT, p_unit TEXT) RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_code TEXT := upper(btrim(coalesce(p_prodcode, '')));
  v_description TEXT := btrim(coalesce(p_description, ''));
  v_unit TEXT := btrim(coalesce(p_unit, ''));
BEGIN
  PERFORM assert_right('PRODUCT', 'PRODUCT_ADD');
  IF v_code = '' THEN v_code := next_code('product', 'prodcode', 'P-'); END IF;
  IF length(v_code) > 10 OR v_description = '' OR length(v_description) > 100
     OR v_unit = '' OR length(v_unit) > 20 THEN
    RAISE EXCEPTION 'Enter a product code (up to 10 characters), description (up to 100), and unit (up to 20).';
  END IF;
  INSERT INTO product (prodcode, description, unit) VALUES (v_code, v_description, v_unit);
  RETURN v_code;
END;
$$;

CREATE OR REPLACE FUNCTION product_update(p_prodcode TEXT, p_description TEXT, p_unit TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('PRODUCT', 'PRODUCT_EDIT');
  IF btrim(coalesce(p_description, '')) = '' OR length(btrim(p_description)) > 100
     OR btrim(coalesce(p_unit, '')) = '' OR length(btrim(p_unit)) > 20 THEN
    RAISE EXCEPTION 'Description and unit are required (100 and 20 characters maximum).';
  END IF;
  UPDATE product SET description = btrim(p_description), unit = btrim(p_unit)
   WHERE prodcode = upper(btrim(coalesce(p_prodcode, '')))
     AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Product not found.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION product_set_deleted(p_prodcode TEXT, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('PRODUCT', 'PRODUCT_DELETE');
  IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this product.'; END IF;
  UPDATE product SET is_deleted = p_deleted
   WHERE prodcode = upper(btrim(coalesce(p_prodcode, '')))
     AND is_deleted IS DISTINCT FROM p_deleted
     AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Product not found or already in the requested status.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION price_add(p_prodcode TEXT, p_effdate DATE, p_unitprice NUMERIC) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_code TEXT := upper(btrim(coalesce(p_prodcode, '')));
BEGIN
  PERFORM assert_right('PRODUCT', 'PRICE_ADD');
  IF p_effdate IS NULL OR p_unitprice IS NULL OR p_unitprice < 0 THEN
    RAISE EXCEPTION 'Enter an effective date and a non-negative unit price.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM product WHERE prodcode = v_code AND NOT is_deleted) THEN
    RAISE EXCEPTION 'Choose an active product.';
  END IF;
  INSERT INTO pricehist (prodcode, effdate, unitprice) VALUES (v_code, p_effdate, p_unitprice);
END;
$$;

CREATE OR REPLACE FUNCTION price_update(p_prodcode TEXT, p_effdate DATE, p_unitprice NUMERIC) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('PRODUCT', 'PRICE_EDIT');
  IF p_unitprice IS NULL OR p_unitprice < 0 THEN RAISE EXCEPTION 'Price must be zero or more.'; END IF;
  UPDATE pricehist SET unitprice = p_unitprice
   WHERE prodcode = upper(btrim(coalesce(p_prodcode, ''))) AND effdate = p_effdate
     AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Price history entry not found.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION price_set_deleted(p_prodcode TEXT, p_effdate DATE, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('PRODUCT', 'PRICE_DELETE');
  IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this price.'; END IF;
  UPDATE pricehist SET is_deleted = p_deleted
   WHERE prodcode = upper(btrim(coalesce(p_prodcode, ''))) AND effdate = p_effdate
     AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Price history entry not found or already in the requested status.'; END IF;
END;
$$;

REVOKE ALL ON FUNCTION product_add(TEXT, TEXT, TEXT), product_update(TEXT, TEXT, TEXT),
  product_set_deleted(TEXT, BOOLEAN), price_add(TEXT, DATE, NUMERIC),
  price_update(TEXT, DATE, NUMERIC), price_set_deleted(TEXT, DATE, BOOLEAN)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION product_add(TEXT, TEXT, TEXT), product_update(TEXT, TEXT, TEXT),
  product_set_deleted(TEXT, BOOLEAN), price_add(TEXT, DATE, NUMERIC),
  price_update(TEXT, DATE, NUMERIC), price_set_deleted(TEXT, DATE, BOOLEAN)
TO authenticated;


-- #####################################################################
-- ##  sprint3_hr.sql
-- #####################################################################

  -- Hope, Inc. ERP - Sprint 3: Human Resources.
  -- Run after db/sprint0_hope_base.sql and db/sprint1_users_and_rights.sql.

  ALTER TABLE job ENABLE ROW LEVEL SECURITY;
  ALTER TABLE department ENABLE ROW LEVEL SECURITY;
  ALTER TABLE employee ENABLE ROW LEVEL SECURITY;
  ALTER TABLE jobhistory ENABLE ROW LEVEL SECURITY;

  DROP POLICY IF EXISTS job_select ON job;
  CREATE POLICY job_select ON job FOR SELECT TO authenticated
    USING (can_view('HR') AND (NOT is_deleted OR is_admin()));
  DROP POLICY IF EXISTS department_select ON department;
  CREATE POLICY department_select ON department FOR SELECT TO authenticated
    USING (can_view('HR') AND (NOT is_deleted OR is_admin()));
  DROP POLICY IF EXISTS employee_select ON employee;
  CREATE POLICY employee_select ON employee FOR SELECT TO authenticated
    USING (can_view('HR') AND (NOT is_deleted OR is_admin()));
  DROP POLICY IF EXISTS jobhistory_select ON jobhistory;
  CREATE POLICY jobhistory_select ON jobhistory FOR SELECT TO authenticated
    USING (can_view('HR') AND has_right('JOBHIST_VIEW') AND (NOT is_deleted OR is_admin()));

  REVOKE ALL ON job, department, employee, jobhistory FROM anon, authenticated;
  GRANT SELECT ON job, department, employee, jobhistory TO authenticated;

  CREATE OR REPLACE FUNCTION hr_assert(p_right TEXT) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM assert_right('HR', p_right);
  END;
  $$;

  CREATE OR REPLACE FUNCTION job_add(p_jobcode TEXT, p_jobdesc TEXT) RETURNS TEXT
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  DECLARE v_code TEXT := upper(btrim(coalesce(p_jobcode, '')));
  BEGIN
    PERFORM hr_assert('JOB_ADD');
    IF v_code = '' THEN v_code := next_code('job', 'jobcode', 'J-'); END IF;
    IF length(v_code) > 10 OR btrim(coalesce(p_jobdesc, '')) = '' OR length(btrim(p_jobdesc)) > 100 THEN
      RAISE EXCEPTION 'Enter a job code (up to 10 characters) and description (up to 100).';
    END IF;
    INSERT INTO job (jobcode, jobdesc) VALUES (v_code, btrim(p_jobdesc));
    RETURN v_code;
  END;
  $$;

  CREATE OR REPLACE FUNCTION job_update(p_jobcode TEXT, p_jobdesc TEXT) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('JOB_EDIT');
    IF btrim(coalesce(p_jobdesc, '')) = '' OR length(btrim(p_jobdesc)) > 100 THEN RAISE EXCEPTION 'Job description is required.'; END IF;
    UPDATE job SET jobdesc = btrim(p_jobdesc) WHERE jobcode = upper(btrim(p_jobcode)) AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Job not found.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION job_set_deleted(p_jobcode TEXT, p_deleted BOOLEAN) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('JOB_DELETE');
    IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this job.'; END IF;
    UPDATE job SET is_deleted = p_deleted WHERE jobcode = upper(btrim(p_jobcode))
      AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Job not found or already in the requested status.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION department_add(p_deptcode TEXT, p_deptname TEXT) RETURNS TEXT
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  DECLARE v_code TEXT := upper(btrim(coalesce(p_deptcode, '')));
  BEGIN
    PERFORM hr_assert('DEPT_ADD');
    IF v_code = '' THEN v_code := next_code('department', 'deptcode', 'D-'); END IF;
    IF length(v_code) > 10 OR btrim(coalesce(p_deptname, '')) = '' OR length(btrim(p_deptname)) > 100 THEN
      RAISE EXCEPTION 'Enter a department code (up to 10 characters) and name (up to 100).';
    END IF;
    INSERT INTO department (deptcode, deptname) VALUES (v_code, btrim(p_deptname));
    RETURN v_code;
  END;
  $$;

  CREATE OR REPLACE FUNCTION department_update(p_deptcode TEXT, p_deptname TEXT) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('DEPT_EDIT');
    IF btrim(coalesce(p_deptname, '')) = '' OR length(btrim(p_deptname)) > 100 THEN RAISE EXCEPTION 'Department name is required.'; END IF;
    UPDATE department SET deptname = btrim(p_deptname) WHERE deptcode = upper(btrim(p_deptcode)) AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Department not found.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION department_set_deleted(p_deptcode TEXT, p_deleted BOOLEAN) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('DEPT_DELETE');
    IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this department.'; END IF;
    UPDATE department SET is_deleted = p_deleted WHERE deptcode = upper(btrim(p_deptcode))
      AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Department not found or already in the requested status.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION employee_add(
    p_empno TEXT, p_lastname TEXT, p_firstname TEXT, p_gender TEXT,
    p_birthdate DATE, p_hiredate DATE, p_sepdate DATE DEFAULT NULL
  ) RETURNS TEXT
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  DECLARE v_code TEXT := upper(btrim(coalesce(p_empno, '')));
  BEGIN
    PERFORM hr_assert('EMPLOYEE_ADD');
    IF v_code = '' THEN v_code := next_code('employee', 'empno', 'E-'); END IF;
    IF length(v_code) > 10 OR btrim(coalesce(p_lastname, '')) = '' OR length(btrim(p_lastname)) > 50
      OR btrim(coalesce(p_firstname, '')) = '' OR length(btrim(p_firstname)) > 50 OR p_hiredate IS NULL THEN
      RAISE EXCEPTION 'Enter an employee code, first and last names, and hire date.';
    END IF;
    INSERT INTO employee (empno, lastname, firstname, gender, birthdate, hiredate, sepdate)
    VALUES (v_code, btrim(p_lastname), btrim(p_firstname), nullif(upper(btrim(coalesce(p_gender, ''))), ''),
            p_birthdate, p_hiredate, p_sepdate);
    RETURN v_code;
  END;
  $$;

  CREATE OR REPLACE FUNCTION employee_update(
    p_empno TEXT, p_lastname TEXT, p_firstname TEXT, p_gender TEXT,
    p_birthdate DATE, p_hiredate DATE, p_sepdate DATE
  ) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('EMPLOYEE_EDIT');
    IF btrim(coalesce(p_lastname, '')) = '' OR length(btrim(p_lastname)) > 50
      OR btrim(coalesce(p_firstname, '')) = '' OR length(btrim(p_firstname)) > 50 OR p_hiredate IS NULL THEN
      RAISE EXCEPTION 'Enter first and last names and a hire date.';
    END IF;
    UPDATE employee SET lastname = btrim(p_lastname), firstname = btrim(p_firstname),
          gender = nullif(upper(btrim(coalesce(p_gender, ''))), ''), birthdate = p_birthdate,
          hiredate = p_hiredate, sepdate = p_sepdate
    WHERE empno = upper(btrim(p_empno)) AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Employee not found.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION employee_set_deleted(p_empno TEXT, p_deleted BOOLEAN) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('EMPLOYEE_DELETE');
    IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this employee.'; END IF;
    UPDATE employee SET is_deleted = p_deleted WHERE empno = upper(btrim(p_empno))
      AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Employee not found or already in the requested status.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION jobhistory_add(
    p_empno TEXT, p_jobcode TEXT, p_effdate DATE, p_salary NUMERIC, p_deptcode TEXT
  ) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('JOBHIST_ADD');
    IF p_effdate IS NULL OR p_salary IS NULL OR p_salary < 0 THEN RAISE EXCEPTION 'Enter an effective date and non-negative salary.'; END IF;
    IF NOT EXISTS (SELECT 1 FROM employee WHERE empno = upper(btrim(p_empno)) AND NOT is_deleted)
      OR NOT EXISTS (SELECT 1 FROM job WHERE jobcode = upper(btrim(p_jobcode)) AND NOT is_deleted)
      OR NOT EXISTS (SELECT 1 FROM department WHERE deptcode = upper(btrim(p_deptcode)) AND NOT is_deleted) THEN
      RAISE EXCEPTION 'Choose an active employee, job and department.';
    END IF;
    INSERT INTO jobhistory (empno, jobcode, effdate, salary, deptcode)
    VALUES (upper(btrim(p_empno)), upper(btrim(p_jobcode)), p_effdate, p_salary, upper(btrim(p_deptcode)));
  END;
  $$;

  CREATE OR REPLACE FUNCTION jobhistory_update(
    p_empno TEXT, p_jobcode TEXT, p_effdate DATE, p_salary NUMERIC, p_deptcode TEXT
  ) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('JOBHIST_EDIT');
    IF p_salary IS NULL OR p_salary < 0 THEN RAISE EXCEPTION 'Salary must be zero or more.'; END IF;
    IF NOT EXISTS (SELECT 1 FROM department WHERE deptcode = upper(btrim(p_deptcode)) AND NOT is_deleted) THEN
      RAISE EXCEPTION 'Choose an active department.';
    END IF;
    UPDATE jobhistory SET salary = p_salary, deptcode = upper(btrim(p_deptcode))
    WHERE empno = upper(btrim(p_empno)) AND jobcode = upper(btrim(p_jobcode)) AND effdate = p_effdate
      AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Job history entry not found.'; END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION jobhistory_set_deleted(
    p_empno TEXT, p_jobcode TEXT, p_effdate DATE, p_deleted BOOLEAN
  ) RETURNS VOID
  LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
  BEGIN
    PERFORM hr_assert('JOBHIST_DELETE');
    IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this job history entry.'; END IF;
    UPDATE jobhistory SET is_deleted = p_deleted
    WHERE empno = upper(btrim(p_empno)) AND jobcode = upper(btrim(p_jobcode)) AND effdate = p_effdate
      AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
    IF NOT FOUND THEN RAISE EXCEPTION 'Job history entry not found or already in the requested status.'; END IF;
  END;
  $$;

  REVOKE ALL ON FUNCTION hr_assert(TEXT), job_add(TEXT, TEXT), job_update(TEXT, TEXT), job_set_deleted(TEXT, BOOLEAN),
    department_add(TEXT, TEXT), department_update(TEXT, TEXT), department_set_deleted(TEXT, BOOLEAN),
    employee_add(TEXT, TEXT, TEXT, TEXT, DATE, DATE, DATE), employee_update(TEXT, TEXT, TEXT, TEXT, DATE, DATE, DATE),
    employee_set_deleted(TEXT, BOOLEAN), jobhistory_add(TEXT, TEXT, DATE, NUMERIC, TEXT),
    jobhistory_update(TEXT, TEXT, DATE, NUMERIC, TEXT), jobhistory_set_deleted(TEXT, TEXT, DATE, BOOLEAN)
  FROM PUBLIC, anon, authenticated;
  GRANT EXECUTE ON FUNCTION job_add(TEXT, TEXT), job_update(TEXT, TEXT), job_set_deleted(TEXT, BOOLEAN),
    department_add(TEXT, TEXT), department_update(TEXT, TEXT), department_set_deleted(TEXT, BOOLEAN),
    employee_add(TEXT, TEXT, TEXT, TEXT, DATE, DATE, DATE), employee_update(TEXT, TEXT, TEXT, TEXT, DATE, DATE, DATE),
    employee_set_deleted(TEXT, BOOLEAN), jobhistory_add(TEXT, TEXT, DATE, NUMERIC, TEXT),
    jobhistory_update(TEXT, TEXT, DATE, NUMERIC, TEXT), jobhistory_set_deleted(TEXT, TEXT, DATE, BOOLEAN)
  TO authenticated;


-- #####################################################################
-- ##  sprint4_sales.sql
-- #####################################################################

-- Hope, Inc. ERP - Sprint 4: Sales, details and payments.
-- Run after db/sprint0_hope_base.sql, db/sprint1_users_and_rights.sql,
-- db/sprint2_customers.sql, db/sprint2_products.sql and db/sprint3_hr.sql.

ALTER TABLE sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE salesdetail ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sales_select ON sales;
CREATE POLICY sales_select ON sales FOR SELECT TO authenticated
  USING (can_view('SALES') AND (NOT is_deleted OR is_admin()));
DROP POLICY IF EXISTS salesdetail_select ON salesdetail;
CREATE POLICY salesdetail_select ON salesdetail FOR SELECT TO authenticated
  USING (can_view('SALES') AND has_right('SALEDETAIL_VIEW') AND (NOT is_deleted OR is_admin()));
DROP POLICY IF EXISTS payment_select ON payment;
CREATE POLICY payment_select ON payment FOR SELECT TO authenticated
  USING (can_view('SALES') AND has_right('SALEDETAIL_VIEW') AND (NOT is_deleted OR is_admin()));

REVOKE ALL ON sales, salesdetail, payment FROM anon, authenticated;
GRANT SELECT ON sales, salesdetail, payment TO authenticated;

CREATE OR REPLACE FUNCTION sales_options() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES');
  RETURN jsonb_build_object(
    'customers', coalesce((SELECT jsonb_agg(jsonb_build_object('custno', custno, 'custname', custname) ORDER BY custno)
      FROM customer WHERE NOT is_deleted), '[]'::jsonb),
    'employees', coalesce((SELECT jsonb_agg(jsonb_build_object('empno', empno, 'firstname', firstname, 'lastname', lastname) ORDER BY empno)
      FROM employee WHERE NOT is_deleted), '[]'::jsonb),
    'products', coalesce((SELECT jsonb_agg(jsonb_build_object('prodcode', prodcode, 'description', description, 'unit', unit) ORDER BY prodcode)
      FROM product WHERE NOT is_deleted), '[]'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION sales_list(p_admin BOOLEAN DEFAULT FALSE)
RETURNS TABLE (
  transno VARCHAR, salesdate DATE, custno VARCHAR, custname VARCHAR, empno VARCHAR, empname TEXT,
  total NUMERIC, paid NUMERIC, balance NUMERIC, is_deleted BOOLEAN, stamp VARCHAR
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES');
  RETURN QUERY
  SELECT s.transno, s.salesdate, s.custno, c.custname, s.empno, e.firstname || ' ' || e.lastname,
         coalesce(t.total, 0)::numeric, coalesce(p.paid, 0)::numeric,
         (coalesce(t.total, 0) - coalesce(p.paid, 0))::numeric,
         CASE WHEN is_admin() AND p_admin THEN s.is_deleted ELSE false END,
         CASE WHEN is_admin() AND p_admin THEN s.stamp ELSE NULL END
    FROM sales s
    JOIN customer c ON c.custno = s.custno
    JOIN employee e ON e.empno = s.empno
    LEFT JOIN LATERAL (
      SELECT sum(l.linetotal) AS total FROM v_saleline l WHERE l.transno = s.transno
    ) t ON true
    LEFT JOIN LATERAL (
      SELECT sum(pm.amount) AS paid FROM payment pm WHERE pm.transno = s.transno AND NOT pm.is_deleted
    ) p ON true
   WHERE NOT s.is_deleted OR (is_admin() AND p_admin)
   ORDER BY s.salesdate DESC, s.transno;
END;
$$;

CREATE OR REPLACE FUNCTION sale_get(p_transno TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE v_result JSONB;
BEGIN
  PERFORM assert_right('SALES', 'SALEDETAIL_VIEW');
  SELECT jsonb_build_object(
    'sale', jsonb_build_object('transno', s.transno, 'salesdate', s.salesdate,
      'custno', s.custno, 'custname', c.custname, 'empno', s.empno,
      'empname', e.firstname || ' ' || e.lastname,
      'is_deleted', CASE WHEN is_admin() THEN s.is_deleted ELSE false END,
      'stamp', CASE WHEN is_admin() THEN s.stamp ELSE NULL END),
    'lines', coalesce((SELECT jsonb_agg(jsonb_build_object(
      'prodcode', d.prodcode, 'description', pr.description, 'unit', pr.unit,
      'quantity', d.quantity, 'unitprice', price_on(d.prodcode, s.salesdate),
      'linetotal', round(d.quantity * coalesce(price_on(d.prodcode, s.salesdate), 0), 2),
      'is_deleted', CASE WHEN is_admin() THEN d.is_deleted ELSE false END,
      'stamp', CASE WHEN is_admin() THEN d.stamp ELSE NULL END) ORDER BY d.prodcode)
      FROM salesdetail d JOIN product pr ON pr.prodcode = d.prodcode
      WHERE d.transno = s.transno AND (NOT d.is_deleted OR is_admin())), '[]'::jsonb),
    'payments', coalesce((SELECT jsonb_agg(jsonb_build_object(
      'orno', pm.orno, 'paydate', pm.paydate, 'amount', pm.amount,
      'is_deleted', CASE WHEN is_admin() THEN pm.is_deleted ELSE false END,
      'stamp', CASE WHEN is_admin() THEN pm.stamp ELSE NULL END)
      ORDER BY pm.paydate, pm.orno)
      FROM payment pm WHERE pm.transno = s.transno AND (NOT pm.is_deleted OR is_admin())), '[]'::jsonb)
  ) INTO v_result
  FROM sales s JOIN customer c ON c.custno = s.custno JOIN employee e ON e.empno = s.empno
  WHERE s.transno = upper(btrim(coalesce(p_transno, ''))) AND (NOT s.is_deleted OR is_admin());
  IF v_result IS NULL THEN RAISE EXCEPTION 'Sale not found.'; END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION sale_add(p_transno TEXT, p_salesdate DATE, p_custno TEXT, p_empno TEXT) RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_code TEXT := upper(btrim(coalesce(p_transno, '')));
BEGIN
  PERFORM assert_right('SALES', 'SALE_ADD');
  IF v_code = '' THEN v_code := next_code('sales', 'transno', 'T-'); END IF;
  IF length(v_code) > 10 OR p_salesdate IS NULL THEN RAISE EXCEPTION 'Enter a valid transaction number and sales date.'; END IF;
  IF NOT EXISTS (SELECT 1 FROM customer WHERE custno = upper(btrim(p_custno)) AND NOT is_deleted)
     OR NOT EXISTS (SELECT 1 FROM employee WHERE empno = upper(btrim(p_empno)) AND NOT is_deleted) THEN
    RAISE EXCEPTION 'Choose an active customer and employee.';
  END IF;
  INSERT INTO sales (transno, salesdate, custno, empno)
  VALUES (v_code, p_salesdate, upper(btrim(p_custno)), upper(btrim(p_empno)));
  RETURN v_code;
END;
$$;

CREATE OR REPLACE FUNCTION sale_update(p_transno TEXT, p_salesdate DATE, p_custno TEXT, p_empno TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES', 'SALE_EDIT');
  IF p_salesdate IS NULL OR NOT EXISTS (SELECT 1 FROM customer WHERE custno = upper(btrim(p_custno)) AND NOT is_deleted)
     OR NOT EXISTS (SELECT 1 FROM employee WHERE empno = upper(btrim(p_empno)) AND NOT is_deleted) THEN
    RAISE EXCEPTION 'Choose a valid date, active customer and active employee.';
  END IF;
  UPDATE sales SET salesdate = p_salesdate, custno = upper(btrim(p_custno)), empno = upper(btrim(p_empno))
   WHERE transno = upper(btrim(p_transno)) AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Sale not found.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION sale_set_deleted(p_transno TEXT, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES', 'SALE_DELETE');
  IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this sale.'; END IF;
  UPDATE sales SET is_deleted = p_deleted WHERE transno = upper(btrim(p_transno))
    AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin());
  IF NOT FOUND THEN RAISE EXCEPTION 'Sale not found or already in the requested status.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION sale_detail_add(p_transno TEXT, p_prodcode TEXT, p_quantity NUMERIC) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_transno TEXT := upper(btrim(coalesce(p_transno, ''))); v_prodcode TEXT := upper(btrim(coalesce(p_prodcode, '')));
BEGIN
  PERFORM assert_right('SALES', 'SALEDETAIL_ADD');
  IF p_quantity IS NULL OR p_quantity <= 0 THEN RAISE EXCEPTION 'Quantity must be greater than zero.'; END IF;
  IF NOT EXISTS (SELECT 1 FROM sales WHERE transno = v_transno AND NOT is_deleted) THEN RAISE EXCEPTION 'Sale not found.'; END IF;
  IF NOT EXISTS (SELECT 1 FROM product WHERE prodcode = v_prodcode AND NOT is_deleted) THEN RAISE EXCEPTION 'Choose an active product.'; END IF;
  IF price_on(v_prodcode, (SELECT salesdate FROM sales WHERE transno = v_transno)) IS NULL THEN
    RAISE EXCEPTION 'This product has no active price on the sale date.';
  END IF;
  INSERT INTO salesdetail (transno, prodcode, quantity) VALUES (v_transno, v_prodcode, p_quantity)
  ON CONFLICT (transno, prodcode) DO UPDATE SET quantity = EXCLUDED.quantity, is_deleted = false
    WHERE salesdetail.is_deleted;
  IF NOT FOUND THEN RAISE EXCEPTION 'This product is already on the sale.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION sale_detail_update(p_transno TEXT, p_prodcode TEXT, p_quantity NUMERIC) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES', 'SALEDETAIL_EDIT');
  IF p_quantity IS NULL OR p_quantity <= 0 THEN RAISE EXCEPTION 'Quantity must be greater than zero.'; END IF;
  UPDATE salesdetail SET quantity = p_quantity
   WHERE transno = upper(btrim(p_transno)) AND prodcode = upper(btrim(p_prodcode))
     AND NOT is_deleted AND EXISTS (SELECT 1 FROM sales WHERE transno = salesdetail.transno AND NOT is_deleted);
  IF NOT FOUND THEN RAISE EXCEPTION 'Sale line not found.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION sale_detail_set_deleted(p_transno TEXT, p_prodcode TEXT, p_deleted BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM assert_right('SALES', 'SALEDETAIL_DELETE');
  IF p_deleted IS NULL THEN RAISE EXCEPTION 'Choose whether to delete or restore this sale line.'; END IF;
  UPDATE salesdetail SET is_deleted = p_deleted
   WHERE transno = upper(btrim(p_transno)) AND prodcode = upper(btrim(p_prodcode))
     AND is_deleted IS DISTINCT FROM p_deleted AND (NOT is_deleted OR is_admin())
     AND EXISTS (SELECT 1 FROM sales WHERE transno = salesdetail.transno AND (NOT is_deleted OR is_admin()));
  IF NOT FOUND THEN RAISE EXCEPTION 'Sale line not found or already in the requested status.'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION payment_add(p_orno TEXT, p_paydate DATE, p_amount NUMERIC, p_transno TEXT) RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_orno TEXT := upper(btrim(coalesce(p_orno, '')));
  v_transno TEXT := upper(btrim(coalesce(p_transno, '')));
  v_total NUMERIC;
  v_paid NUMERIC;
BEGIN
  PERFORM assert_right('SALES', 'SALE_EDIT');
  IF v_orno = '' THEN v_orno := next_code('payment', 'orno', 'OR-', 4); END IF;
  IF length(v_orno) > 12 OR p_paydate IS NULL OR p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Enter a receipt number, payment date and amount greater than zero.';
  END IF;
  SELECT coalesce(sum(l.linetotal), 0) INTO v_total FROM v_saleline l WHERE l.transno = v_transno;
  IF NOT EXISTS (SELECT 1 FROM sales WHERE transno = v_transno AND NOT is_deleted) THEN RAISE EXCEPTION 'Sale not found.'; END IF;
  SELECT coalesce(sum(amount), 0) INTO v_paid FROM payment WHERE transno = v_transno AND NOT is_deleted;
  IF p_amount > v_total - v_paid THEN RAISE EXCEPTION 'Payment exceeds the outstanding balance.'; END IF;
  INSERT INTO payment (orno, paydate, amount, transno) VALUES (v_orno, p_paydate, p_amount, v_transno);
  RETURN v_orno;
END;
$$;

REVOKE ALL ON FUNCTION sales_options(), sales_list(BOOLEAN), sale_get(TEXT), sale_add(TEXT, DATE, TEXT, TEXT),
  sale_update(TEXT, DATE, TEXT, TEXT), sale_set_deleted(TEXT, BOOLEAN),
  sale_detail_add(TEXT, TEXT, NUMERIC), sale_detail_update(TEXT, TEXT, NUMERIC),
  sale_detail_set_deleted(TEXT, TEXT, BOOLEAN), payment_add(TEXT, DATE, NUMERIC, TEXT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION sales_options(), sales_list(BOOLEAN), sale_get(TEXT), sale_add(TEXT, DATE, TEXT, TEXT),
  sale_update(TEXT, DATE, TEXT, TEXT), sale_set_deleted(TEXT, BOOLEAN),
  sale_detail_add(TEXT, TEXT, NUMERIC), sale_detail_update(TEXT, TEXT, NUMERIC),
  sale_detail_set_deleted(TEXT, TEXT, BOOLEAN), payment_add(TEXT, DATE, NUMERIC, TEXT)
TO authenticated;


-- #####################################################################
-- ##  sprint4_reports.sql
-- #####################################################################

-- =====================================================================
-- Hope, Inc. ERP - Sprint 4: Reports (Student Guide 3.7)
--
-- Run after db/sprint0_hope_base.sql and db/sprint1_users_and_rights.sql
-- (see the run order at the top of sprint0). Safe to run more than once.
--
-- What it adds: seven read-only reports for reports.html. Each one is a
-- SECURITY DEFINER function that first checks the REPORTS module and its
-- own right, then reads the tables directly - so a User with a report
-- right needs no Customer, Product, HR or Sales rights. Reports never
-- change data, so they add no stamps and no audit_log rows.
--
--   function                                   right needed
--   report_top_customers(p_from, p_to, p_top)  REPORT_TOP_CUSTOMERS
--   report_product_master()                    REPORT_PRODUCT_MASTER
--   report_top_products(p_from, p_to, p_top)   REPORT_TOP_PRODUCTS
--   report_active_employees()                  REPORT_ACTIVE_EMPLOYEES
--   report_all_employees()                     REPORT_ALL_EMPLOYEES
--   report_employee_options()                  REPORT_EMP_JOB_HISTORY  (the Employee picker)
--   report_employee_job_history(p_empno)       REPORT_EMP_JOB_HISTORY
--   report_top_sales(p_from, p_to, p_top)      REPORT_TOP_SALES
--   dashboard_stats()                          dashboard counts + scoped activity
--
-- Rules shared by the three "Top" reports
--   * Amounts come from v_saleline: every active line of every active sale,
--     priced on the sale date. A customer, product or employee that was
--     soft-deleted later still shows (with its name), so the three reports
--     always agree with each other (sample data: 884.50 in each).
--   * p_from / p_to filter on the sales date. Leave one empty for an
--     open-ended range; a From date after the To date is refused.
--   * p_top = how many rows: empty means 10, allowed 1 to 1000.
--   * rank = row_number(): highest amount first, equal amounts ordered by
--     code. Equal amounts therefore get different ranks, and "Top N"
--     never returns more than N rows.
-- Deleted rows are never reported, for Users and Admins alike.
-- =====================================================================

-- Complete the dashboard metrics after all transaction tables are available.
-- Dashboard summaries never expose old/new record values. Users and Admins
-- see only events attributed to their own JWT email; Superadmins see all.
-- This helper is called inside dashboard_stats(), not exposed as an RPC.
CREATE OR REPLACE FUNCTION dashboard_recent_activity() RETURNS JSON
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_role TEXT := app_role();
  v_email TEXT := lower(NULLIF(auth.jwt() ->> 'email', ''));
  v_activity JSON;
BEGIN
  IF v_role IS NULL THEN
    RETURN '[]'::JSON;
  END IF;

  IF v_role = 'superadmin' THEN
    SELECT coalesce(json_agg(json_build_object(
             'id', recent.id,
             'table_name', recent.table_name,
             'row_key', recent.row_key,
             'action', recent.action,
             'changed_by', recent.changed_by,
             'changed_at', recent.changed_at
           ) ORDER BY recent.changed_at DESC, recent.id DESC), '[]'::JSON)
      INTO v_activity
      FROM (
        SELECT a.id, a.table_name, a.row_key, a.action, a.changed_by, a.changed_at
          FROM public.audit_log a
         ORDER BY a.changed_at DESC, a.id DESC
         LIMIT 5
      ) recent;
    RETURN v_activity;
  END IF;

  IF v_role NOT IN ('user', 'admin') OR v_email IS NULL THEN
    RETURN '[]'::JSON;
  END IF;

  SELECT coalesce(json_agg(json_build_object(
           'id', recent.id,
           'table_name', recent.table_name,
           'row_key', NULL,
           'action', recent.action,
           'changed_by', NULL,
           'changed_at', recent.changed_at
         ) ORDER BY recent.changed_at DESC, recent.id DESC), '[]'::JSON)
    INTO v_activity
    FROM (
      SELECT a.id, a.table_name, a.action, a.changed_at
        FROM public.audit_log a
       WHERE lower(a.changed_by) = v_email
       ORDER BY a.changed_at DESC, a.id DESC
       LIMIT 5
    ) recent;
  RETURN v_activity;
END;
$$;

CREATE OR REPLACE FUNCTION dashboard_stats() RETURNS JSON
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_month_start DATE := date_trunc('month', local_today()::timestamp)::date;
  v_next_month DATE := (date_trunc('month', local_today()::timestamp) + interval '1 month')::date;
BEGIN
  RETURN json_build_object(
    'customers', CASE WHEN can_view('CUSTOMER') THEN (SELECT count(*) FROM customer WHERE NOT is_deleted) END,
    'products', CASE WHEN can_view('PRODUCT') THEN (SELECT count(*) FROM product WHERE NOT is_deleted) END,
    'employees', CASE WHEN can_view('HR') THEN (SELECT count(*) FROM employee WHERE NOT is_deleted AND sepdate IS NULL) END,
    'sales', CASE WHEN can_view('SALES') THEN (SELECT count(*) FROM sales WHERE NOT is_deleted) END,
    'open_sales', CASE WHEN can_view('SALES') THEN (
      SELECT count(*) FROM sales s
       WHERE NOT s.is_deleted
         AND (SELECT coalesce(sum(round(d.quantity * coalesce(price_on(d.prodcode, s.salesdate), 0), 2)), 0)
                FROM salesdetail d WHERE d.transno = s.transno AND NOT d.is_deleted)
             > (SELECT coalesce(sum(pm.amount), 0)
                  FROM payment pm WHERE pm.transno = s.transno AND NOT pm.is_deleted)
    ) END,
    'revenue_month', CASE WHEN can_view('SALES') THEN (
      SELECT coalesce(sum(l.linetotal), 0) FROM v_saleline l
       WHERE l.salesdate >= v_month_start AND l.salesdate < v_next_month
    ) END,
    'recent_activity', dashboard_recent_activity()
  );
END;
$$;


-- ---------------------------------------------------------------------
-- Helper: checks the From / To / Top inputs and returns the row limit.
-- Internal - only the report functions below call it.
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_check_top(DATE, DATE, INT);
CREATE OR REPLACE FUNCTION report_check_top(p_from DATE, p_to DATE, p_top INT) RETURNS INT
LANGUAGE plpgsql IMMUTABLE SET search_path = public AS $$
BEGIN
  IF p_from IS NOT NULL AND p_to IS NOT NULL AND p_from > p_to THEN
    RAISE EXCEPTION 'The From date must be on or before the To date.';
  END IF;
  IF p_top IS NOT NULL AND (p_top < 1 OR p_top > 1000) THEN
    RAISE EXCEPTION 'Top N must be a whole number from 1 to 1000.';
  END IF;
  RETURN coalesce(p_top, 10);
END;
$$;


-- ---------------------------------------------------------------------
-- 1. Top Customers by Sales
-- ---------------------------------------------------------------------
-- "#variable_conflict use_column": the output columns (custno ...) are also
-- variables inside the function; this tells PostgreSQL that a name in the
-- query means the table column.
DROP FUNCTION IF EXISTS report_top_customers(DATE, DATE, INT);
CREATE OR REPLACE FUNCTION report_top_customers(
  p_from DATE DEFAULT NULL, p_to DATE DEFAULT NULL, p_top INT DEFAULT NULL
) RETURNS TABLE (rank BIGINT, custno VARCHAR, custname VARCHAR, total_sales NUMERIC)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE
  v_top INT;
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_TOP_CUSTOMERS');
  v_top := report_check_top(p_from, p_to, p_top);

  RETURN QUERY
  SELECT row_number() OVER (ORDER BY t.total DESC, t.custno),
         t.custno, c.custname, t.total
    FROM (SELECT l.custno, sum(l.linetotal) AS total
            FROM v_saleline l
           WHERE (p_from IS NULL OR l.salesdate >= p_from)
             AND (p_to   IS NULL OR l.salesdate <= p_to)
           GROUP BY l.custno) t
    JOIN customer c ON c.custno = t.custno      -- deleted customers too (see the top of the file)
   ORDER BY t.total DESC, t.custno
   LIMIT v_top;
END;
$$;


-- ---------------------------------------------------------------------
-- 2. Product Master List (Current Price): active products and the price
--    in force today (NULL when the product has no price yet).
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_product_master();
CREATE OR REPLACE FUNCTION report_product_master()
RETURNS TABLE (prodcode VARCHAR, description VARCHAR, unit VARCHAR, current_price NUMERIC)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_PRODUCT_MASTER');

  RETURN QUERY
  SELECT p.prodcode, p.description, p.unit, price_on(p.prodcode, local_today())
    FROM product p
   WHERE NOT p.is_deleted
   ORDER BY p.prodcode;
END;
$$;


-- ---------------------------------------------------------------------
-- 3. Top Products by Sales Amount (ranked by amount, not by quantity)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_top_products(DATE, DATE, INT);
CREATE OR REPLACE FUNCTION report_top_products(
  p_from DATE DEFAULT NULL, p_to DATE DEFAULT NULL, p_top INT DEFAULT NULL
) RETURNS TABLE (rank BIGINT, prodcode VARCHAR, description VARCHAR, unit VARCHAR,
                 qty_sold NUMERIC, sales_amount NUMERIC)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE
  v_top INT;
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_TOP_PRODUCTS');
  v_top := report_check_top(p_from, p_to, p_top);

  RETURN QUERY
  SELECT row_number() OVER (ORDER BY t.amount DESC, t.prodcode),
         t.prodcode, p.description, p.unit, t.qty, t.amount
    FROM (SELECT l.prodcode, sum(l.quantity) AS qty, sum(l.linetotal) AS amount
            FROM v_saleline l
           WHERE (p_from IS NULL OR l.salesdate >= p_from)
             AND (p_to   IS NULL OR l.salesdate <= p_to)
           GROUP BY l.prodcode) t
    JOIN product p ON p.prodcode = t.prodcode   -- deleted products too
   ORDER BY t.amount DESC, t.prodcode
   LIMIT v_top;
END;
$$;


-- ---------------------------------------------------------------------
-- 4. Active Employees (Not Separated)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_active_employees();
CREATE OR REPLACE FUNCTION report_active_employees()
RETURNS TABLE (empno VARCHAR, lastname VARCHAR, firstname VARCHAR, gender TEXT,
               birthdate DATE, hiredate DATE)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_ACTIVE_EMPLOYEES');

  RETURN QUERY
  SELECT e.empno, e.lastname, e.firstname, e.gender::text, e.birthdate, e.hiredate
    FROM employee e
   WHERE NOT e.is_deleted AND e.sepdate IS NULL   -- same rule as the dashboard count
   ORDER BY e.empno;
END;
$$;


-- ---------------------------------------------------------------------
-- 5. All Employees (Including Separated)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_all_employees();
CREATE OR REPLACE FUNCTION report_all_employees()
RETURNS TABLE (empno VARCHAR, lastname VARCHAR, firstname VARCHAR, gender TEXT,
               birthdate DATE, hiredate DATE, sepdate DATE, employment_status TEXT)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_ALL_EMPLOYEES');

  RETURN QUERY
  SELECT e.empno, e.lastname, e.firstname, e.gender::text, e.birthdate, e.hiredate, e.sepdate,
         CASE WHEN e.sepdate IS NULL THEN 'Active' ELSE 'Separated' END
    FROM employee e
   WHERE NOT e.is_deleted
   ORDER BY e.empno;
END;
$$;


-- ---------------------------------------------------------------------
-- 6. Employee Job History: the picker, then one employee's history
-- ---------------------------------------------------------------------
-- Employees for the picker (separated ones included, deleted ones not).
-- Needs the job-history report right, not the HR module.
DROP FUNCTION IF EXISTS report_employee_options();
CREATE OR REPLACE FUNCTION report_employee_options()
RETURNS TABLE (empno VARCHAR, name TEXT)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_EMP_JOB_HISTORY');

  RETURN QUERY
  SELECT e.empno, e.firstname || ' ' || e.lastname
    FROM employee e
   WHERE NOT e.is_deleted
   ORDER BY e.empno;
END;
$$;

-- Active job-history rows of one employee, newest first. Job and department
-- names are shown even if that job or department was deleted later.
DROP FUNCTION IF EXISTS report_employee_job_history(TEXT);
CREATE OR REPLACE FUNCTION report_employee_job_history(p_empno TEXT)
RETURNS TABLE (effdate DATE, jobcode VARCHAR, jobdesc VARCHAR, deptcode VARCHAR,
               deptname VARCHAR, salary NUMERIC)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE
  v_empno TEXT := upper(btrim(coalesce(p_empno, '')));
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_EMP_JOB_HISTORY');
  IF v_empno = '' THEN
    RAISE EXCEPTION 'Choose an employee.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM employee e WHERE e.empno = v_empno AND NOT e.is_deleted) THEN
    RAISE EXCEPTION 'Employee % not found. Choose an employee from the list.', v_empno;
  END IF;

  RETURN QUERY
  SELECT h.effdate, h.jobcode, j.jobdesc, h.deptcode, d.deptname, h.salary
    FROM jobhistory h
    JOIN job j        ON j.jobcode  = h.jobcode
    JOIN department d ON d.deptcode = h.deptcode
   WHERE h.empno = v_empno AND NOT h.is_deleted
   ORDER BY h.effdate DESC, h.jobcode;
END;
$$;


-- ---------------------------------------------------------------------
-- 7. Top Sales (one row per sale transaction)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_top_sales(DATE, DATE, INT);
CREATE OR REPLACE FUNCTION report_top_sales(
  p_from DATE DEFAULT NULL, p_to DATE DEFAULT NULL, p_top INT DEFAULT NULL
) RETURNS TABLE (rank BIGINT, transno VARCHAR, salesdate DATE, custno VARCHAR, custname VARCHAR,
                 empno VARCHAR, empname TEXT, total NUMERIC)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE
  v_top INT;
BEGIN
  PERFORM assert_right('REPORTS', 'REPORT_TOP_SALES');
  v_top := report_check_top(p_from, p_to, p_top);

  RETURN QUERY
  SELECT row_number() OVER (ORDER BY t.amount DESC, t.transno),
         t.transno, t.salesdate, t.custno, c.custname,
         t.empno, e.firstname || ' ' || e.lastname, t.amount
    FROM (SELECT l.transno, l.salesdate, l.custno, l.empno, sum(l.linetotal) AS amount
            FROM v_saleline l
           WHERE (p_from IS NULL OR l.salesdate >= p_from)
             AND (p_to   IS NULL OR l.salesdate <= p_to)
           GROUP BY l.transno, l.salesdate, l.custno, l.empno) t
    JOIN customer c ON c.custno = t.custno      -- deleted customers and employees too
    JOIN employee e ON e.empno  = t.empno
   ORDER BY t.amount DESC, t.transno
   LIMIT v_top;
END;
$$;


-- ---------------------------------------------------------------------
-- Function grants: signed-in users only (each report checks its right);
-- the helper is internal (revoked, never granted).
-- ---------------------------------------------------------------------
REVOKE ALL ON FUNCTION
  report_check_top(DATE, DATE, INT),
  dashboard_recent_activity(),
  report_top_customers(DATE, DATE, INT), report_product_master(), report_top_products(DATE, DATE, INT),
  report_active_employees(), report_all_employees(), report_employee_options(),
  report_employee_job_history(TEXT), report_top_sales(DATE, DATE, INT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  report_top_customers(DATE, DATE, INT), report_product_master(), report_top_products(DATE, DATE, INT),
  report_active_employees(), report_all_employees(), report_employee_options(),
  report_employee_job_history(TEXT), report_top_sales(DATE, DATE, INT)
TO authenticated;


-- #####################################################################
-- ##  seed_sample_data.sql
-- #####################################################################

-- =====================================================================
-- Hope, Inc. ERP - sample data (Student Guide 4.1, step 2)
--
-- The rows shown in the guide's screenshots, so every screen and report
-- can be tried at once. Run after the other db/ files. Safe to run again:
-- rows that already exist are left alone, and a sample row is only marked
-- deleted if nobody has touched it since it was added.
--
-- Check: the three active sales add up to 884.50, and so do the Top
-- Customers and Top Products reports (guide 3.7, "TRY IT").
-- =====================================================================

SELECT set_config('app.username', 'system', false);   -- stamps read "CREATED system ..."

INSERT INTO customer (custno, custname, address, payterms) VALUES
  ('C-001', 'Acme Corporation',  '123 Main St, Metro City',     'Net 30'),
  ('C-002', 'Globex Industries', '456 Oak Ave, Harbor Town',    'Net 45'),
  ('C-003', 'Initech LLC',       '789 Pine Rd, Silicon Valley', 'COD'),
  ('C-004', 'Umbrella Corp',     '1 Raccoon City Blvd',         'Prepaid'),
  ('C-005', 'Stark Enterprises', '200 Park Avenue, New York',   'Net 15')
ON CONFLICT (custno) DO NOTHING;

INSERT INTO product (prodcode, description, unit) VALUES
  ('P-001', 'Industrial Widget A',  'pcs'),
  ('P-002', 'Steel Bracket Heavy',  'pcs'),
  ('P-003', 'Lubricant Oil 5L',     'can'),
  ('P-004', 'Safety Gloves XL',     'pair'),
  ('P-005', 'Copper Wire 2.5mm',    'meter')
ON CONFLICT (prodcode) DO NOTHING;

-- P-001 had a price change; P-004 has no price (shows "—").
INSERT INTO pricehist (prodcode, effdate, unitprice) VALUES
  ('P-001', '2026-01-01', 12.50),
  ('P-001', '2026-06-01', 13.75),
  ('P-002', '2026-01-01', 48.50),
  ('P-003', '2026-02-01', 28.00),
  ('P-005', '2026-01-15',  2.35)
ON CONFLICT (prodcode, effdate) DO NOTHING;

INSERT INTO job (jobcode, jobdesc) VALUES
  ('J-001', 'Software Engineer'),
  ('J-002', 'Sales Manager'),
  ('J-003', 'HR Specialist'),
  ('J-004', 'Accountant')
ON CONFLICT (jobcode) DO NOTHING;

INSERT INTO department (deptcode, deptname) VALUES
  ('D-001', 'Engineering'),
  ('D-002', 'Sales'),
  ('D-003', 'Human Resources'),
  ('D-004', 'Finance')
ON CONFLICT (deptcode) DO NOTHING;

INSERT INTO employee (empno, lastname, firstname, gender, birthdate, hiredate, sepdate) VALUES
  ('E-001', 'Santos', 'Maria', 'F', '1990-05-12', '2020-03-01', NULL),
  ('E-002', 'Reyes',  'Juan',  'M', '1988-11-03', '2019-07-15', NULL),
  ('E-003', 'Cruz',   'Ana',   'F', '1995-02-20', '2021-01-10', NULL),
  ('E-004', 'García', 'Pedro', 'M', '1985-08-30', '2018-05-01', '2025-12-31')
ON CONFLICT (empno) DO NOTHING;

INSERT INTO jobhistory (empno, jobcode, effdate, salary, deptcode) VALUES
  ('E-001', 'J-001', '2020-03-01', 45000, 'D-001'),
  ('E-001', 'J-001', '2023-01-01', 52000, 'D-001'),
  ('E-002', 'J-002', '2019-07-15', 60000, 'D-002'),
  ('E-003', 'J-003', '2021-01-10', 38000, 'D-003'),
  ('E-004', 'J-004', '2018-05-01', 40000, 'D-004')
ON CONFLICT (empno, jobcode, effdate) DO NOTHING;

INSERT INTO sales (transno, salesdate, custno, empno) VALUES
  ('T-001', '2026-10-01', 'C-001', 'E-002'),
  ('T-002', '2026-10-05', 'C-002', 'E-001'),
  ('T-003', '2026-10-08', 'C-003', 'E-002'),
  ('T-004', '2026-09-20', 'C-005', 'E-003')
ON CONFLICT (transno) DO NOTHING;

-- T-001 = 10 x 13.75 + 2 x 48.50 = 234.50   T-002 = 5 x 28.00 = 140.00
-- T-003 = 20 x 13.75 + 100 x 2.35 = 510.00  T-004 is deleted, so it shows 0.00
INSERT INTO salesdetail (transno, prodcode, quantity) VALUES
  ('T-001', 'P-001',  10),
  ('T-001', 'P-002',   2),
  ('T-002', 'P-003',   5),
  ('T-003', 'P-001',  20),
  ('T-003', 'P-005', 100),
  ('T-004', 'P-002',   3)
ON CONFLICT (transno, prodcode) DO NOTHING;

-- T-001 paid in full, T-002 part-paid (balance 40.00), T-003 unpaid.
INSERT INTO payment (orno, paydate, amount, transno) VALUES
  ('OR-0001', '2026-10-01', 234.50, 'T-001'),
  ('OR-0002', '2026-10-06', 100.00, 'T-002')
ON CONFLICT (orno) DO NOTHING;

-- The soft-deleted rows in the screenshots (only if still untouched)
UPDATE customer   SET is_deleted = true WHERE custno   = 'C-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';
UPDATE product    SET is_deleted = true WHERE prodcode = 'P-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';
UPDATE job        SET is_deleted = true WHERE jobcode  = 'J-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';
UPDATE department SET is_deleted = true WHERE deptcode = 'D-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';
UPDATE employee   SET is_deleted = true WHERE empno    = 'E-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';
UPDATE sales      SET is_deleted = true WHERE transno  = 'T-004' AND NOT is_deleted AND stamp LIKE 'CREATED system %';

SELECT set_config('app.username', '', false);
