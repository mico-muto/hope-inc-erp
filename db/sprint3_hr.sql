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
