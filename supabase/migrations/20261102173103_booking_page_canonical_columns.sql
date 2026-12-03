BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
-- The actual paginated Dashboard route referenced three absent booking columns.
-- Keep response keys/types; do not mislabel an aggregate discount as a voucher.
DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('public.get_lounge_bookings_page(uuid,integer,integer)'::regprocedure);
 IF position('COALESCE(b.user_email, p.email)' IN s)=0
   OR position('''voucher_discount'', b.voucher_discount' IN s)=0
   OR position('''voucher_code'', b.voucher_code' IN s)=0 THEN
   RAISE EXCEPTION 'BOOKING_PAGE_COLUMNS_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'COALESCE(b.user_email, p.email)','p.email');
 s:=replace(s,'''voucher_discount'', b.voucher_discount','''voucher_discount'', NULL::numeric');
 s:=replace(s,'''voucher_code'', b.voucher_code','''voucher_code'', b.applied_voucher_code');
 EXECUTE s;
END $patch$;
COMMIT;
