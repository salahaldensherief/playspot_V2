-- A verified partial deposit is permission to start, not full collection.
BEGIN;
DO $patch$
DECLARE s text; old text:=$old$       AND (v_booking.payment_method IS DISTINCT FROM 'cash'
         OR COALESCE(v_booking.payment_status, 'unpaid') NOT IN ('unpaid', 'partial'))$old$;
BEGIN
 s:=pg_get_functiondef('public.start_booking_session(uuid)'::regprocedure);
 IF (length(s)-length(replace(s,old,'')))/length(old)<>1 THEN RAISE EXCEPTION 'VERIFIED_DEPOSIT_START_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,old,$new$       AND NOT (
         (v_booking.payment_method='cash' AND COALESCE(v_booking.payment_status,'unpaid') IN ('unpaid','partial')
           AND (v_booking.selected_activity_id IS NULL OR v_booking.deposit_required IS NOT TRUE))
         OR (v_booking.payment_status='partial' AND v_booking.deposit_required IS TRUE AND v_booking.deposit_paid IS TRUE
           AND v_booking.deposit_amount>0 AND v_booking.deposit_amount<v_booking.total_price
           AND EXISTS(SELECT 1 FROM private.booking_money_movements m WHERE m.booking_id=v_booking.id
             GROUP BY m.booking_id HAVING sum(m.amount_minor)>=(v_booking.deposit_amount*100)::bigint
               AND bool_or(m.movement_type='collection' AND m.collection_purpose='deposit' AND m.amount_minor>0)))
       )$new$);
 EXECUTE s;
 s:=pg_get_functiondef('public.create_my_booking_checkout(uuid,jsonb,jsonb,text,text,text,text)'::regprocedure);
 IF position('  v_lounge_id := (v_quote->>''lounge_id'')::uuid;' IN s)=0 THEN RAISE EXCEPTION 'ACTIVITY_DEPOSIT_CHECKOUT_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'  v_lounge_id := (v_quote->>''lounge_id'')::uuid;', $new$
  IF v_has_activity AND v_clean_payment_method='cash'
    AND (v_quote->'reservation_deposit'->>'required')::boolean IS TRUE
    AND (v_quote->'reservation_deposit'->>'amount')::numeric>0 THEN
    RAISE EXCEPTION 'DEPOSIT_REQUIRES_MANUAL_TRANSFER' USING ERRCODE='23514';
  END IF;
  v_lounge_id := (v_quote->>'lounge_id')::uuid;$new$);
 EXECUTE s;
END $patch$;
COMMIT;
