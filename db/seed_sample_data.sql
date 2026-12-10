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
