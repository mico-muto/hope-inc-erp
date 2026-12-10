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
