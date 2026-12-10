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
