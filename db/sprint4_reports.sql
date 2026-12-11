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
