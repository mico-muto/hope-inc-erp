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
