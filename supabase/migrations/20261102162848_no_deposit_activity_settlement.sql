BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

-- Booking without an upfront obligation is not a transfer attestation. Keep the
-- legacy sender requirement, but do not request a fictitious transfer for an
-- activity quote whose authoritative deposit policy explicitly requires none.
DO $patch$
DECLARE s text; old text:=$old$  IF v_clean_payment_method = 'manual_transfer'
     AND v_clean_sender IS NULL THEN
    RAISE EXCEPTION 'sender_wallet_phone is required for manual_transfer'
      USING ERRCODE = '22023';
  END IF;$old$;
BEGIN
 s:=pg_get_functiondef('private.build_my_booking_checkout_quote(uuid,uuid,jsonb,jsonb,text)'::regprocedure);
 IF position('  RETURN v_result || jsonb_build_object(''reservation_deposit''' IN s)=0 THEN
   RAISE EXCEPTION 'NO_DEPOSIT_QUOTE_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'  RETURN v_result || jsonb_build_object(''reservation_deposit''',$new$
  v_result:=v_result || jsonb_build_object('payment_after_play_allowed',
    NOT EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r WHERE NULLIF(r->>'activity_id','') IS NULL)
    AND (private.checkout_reservation_deposit(v_result)->>'required')::boolean IS FALSE
    AND NOT EXISTS(SELECT 1 FROM public.lounges l WHERE l.id=v_lounge_id
      AND l.require_prepaid_first_time IS TRUE AND COALESCE((SELECT completed_bookings_count FROM public.profiles WHERE id=p_user_id),0)=0));
  RETURN v_result || jsonb_build_object('reservation_deposit'$new$);
 EXECUTE s;

 s:=pg_get_functiondef('public.create_my_booking_checkout(uuid,jsonb,jsonb,text,text,text,text)'::regprocedure);
 IF position(old IN s)=0 THEN RAISE EXCEPTION 'NO_DEPOSIT_CHECKOUT_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,old,'');
 s:=replace(s,'  v_lounge_id := (v_quote->>''lounge_id'')::uuid;',$new$
  IF v_clean_payment_method='manual_transfer' AND v_clean_sender IS NULL
    AND (NOT v_has_activity OR v_quote->>'payment_after_play_allowed' IS DISTINCT FROM 'true') THEN
    RAISE EXCEPTION 'sender_wallet_phone is required for manual_transfer' USING ERRCODE='22023'; END IF;
  v_lounge_id := (v_quote->>'lounge_id')::uuid;$new$);
 EXECUTE s;

 s:=pg_get_functiondef('public.validate_booking_payment_policy()'::regprocedure);
 IF position('     AND NULLIF(btrim(NEW.sender_wallet_phone), '''') IS NULL THEN' IN s)=0 THEN
   RAISE EXCEPTION 'NO_DEPOSIT_PAYMENT_POLICY_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'     AND NULLIF(btrim(NEW.sender_wallet_phone), '''') IS NULL THEN',$new$
     AND NULLIF(btrim(NEW.sender_wallet_phone), '') IS NULL
     AND NOT (NEW.selected_activity_id IS NOT NULL AND (
       (TG_OP='INSERT' AND EXISTS(SELECT 1 FROM public.lounges l WHERE l.id=NEW.lounge_id
         AND l.require_deposit_for_future IS FALSE
         AND (l.require_prepaid_first_time IS FALSE OR NOT NEW.is_first_booking)))
       OR (TG_OP='UPDATE' AND OLD.deposit_required IS FALSE
         AND OLD.pricing_snapshot->'reservation_deposit_policy'->>'required'='false'))) THEN$new$);
 EXECUTE s;

 s:=pg_get_functiondef('public.start_booking_session(uuid)'::regprocedure);
 IF position('(v_booking.payment_status=''partial'' AND v_booking.deposit_required IS TRUE' IN s)=0 THEN
   RAISE EXCEPTION 'NO_DEPOSIT_SESSION_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'         OR (v_booking.payment_status=''partial'' AND v_booking.deposit_required IS TRUE',$new$
         OR (v_booking.selected_activity_id IS NOT NULL AND v_booking.payment_method='manual_transfer'
           AND v_booking.payment_status='unpaid' AND v_booking.deposit_required IS FALSE
           AND v_booking.pricing_snapshot->'reservation_deposit_policy'->>'required'='false'
           AND v_booking.confirmation_status='confirmed'
           AND NOT EXISTS(SELECT 1 FROM public.lounges l WHERE l.id=v_booking.lounge_id
             AND l.require_prepaid_first_time IS TRUE AND COALESCE((SELECT completed_bookings_count FROM public.profiles WHERE id=v_booking.user_id),0)=0))
         OR (v_booking.payment_status='partial' AND v_booking.deposit_required IS TRUE$new$);
 EXECUTE s;

 -- This route starts an already Open Time booking; it must never silently
 -- convert a fixed reservation, drop its deposit requirement or reprice it.
 s:=pg_get_functiondef('public.start_open_time_booking_session(uuid)'::regprocedure);
 IF md5(s)<>'a03b2cf20bf24c7c413c300ad0f56c8f' THEN RAISE EXCEPTION 'OPEN_TIME_BOOKING_START_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'  SELECT l.*',$new$
  PERFORM private.require_active_booking_actor();
  IF v_booking.is_open_time IS NOT TRUE THEN
    RAISE EXCEPTION 'BOOKING_NOT_OPEN_TIME' USING ERRCODE='55000'; END IF;
  SELECT l.*$new$);
 EXECUTE s;
END $patch$;

-- Narrow additive settlement: a completed, explicitly no-deposit activity
-- booking with no previous collection. Partial/mixed or historical records fail
-- closed for reconciliation; the existing deposit + cash path is unchanged.
CREATE FUNCTION public.verify_booking_no_deposit_transfer(
 p_booking_id uuid,p_shift_id uuid,p_operation_id uuid,
 p_evidence_reference text,p_expected_amount_minor bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $body$
DECLARE
 actor uuid:=auth.uid(); b public.bookings%ROWTYPE; old private.booking_money_movements%ROWTYPE;
 payment public.payments%ROWTYPE; shift_payment uuid; movement uuid;
 rate numeric; amount numeric; commission numeric;
BEGIN
 IF actor IS NULL THEN RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE='28000'; END IF;
 IF p_booking_id IS NULL OR p_shift_id IS NULL OR p_operation_id IS NULL
   OR p_expected_amount_minor IS NULL OR p_expected_amount_minor<=0
   OR p_evidence_reference IS NULL OR length(btrim(p_evidence_reference)) NOT BETWEEN 1 AND 500 THEN
   RAISE EXCEPTION 'INVALID_TRANSFER_SETTLEMENT_REQUEST' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_booking_id::text,0));
 SELECT * INTO b FROM public.bookings WHERE id=p_booking_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
 PERFORM private.assert_cash_collector(actor,b.lounge_id);
 SELECT * INTO old FROM private.booking_money_movements WHERE operation_id=p_operation_id;
 IF FOUND THEN
   IF old.booking_id IS DISTINCT FROM p_booking_id OR old.shift_id IS DISTINCT FROM p_shift_id
     OR old.verified_by IS DISTINCT FROM actor OR old.payment_method<>'manual_transfer'
     OR old.collection_purpose<>'settlement' OR old.funds_holder<>'lounge'
     OR old.amount_minor IS DISTINCT FROM p_expected_amount_minor
     OR old.evidence_reference IS DISTINCT FROM btrim(p_evidence_reference) THEN
     RAISE EXCEPTION 'TRANSFER_SETTLEMENT_REPLAY_CONFLICT' USING ERRCODE='22023'; END IF;
   RETURN jsonb_build_object('booking_id',b.id,'shift_id',p_shift_id,'operation_id',p_operation_id,
     'movement_id',old.id,'collected_minor',old.amount_minor,'replayed',true);
 END IF;
 PERFORM private.lock_cash_collection_shift(p_shift_id,b.lounge_id);
 IF b.status<>'completed'::public.booking_status OR b.selected_activity_id IS NULL
   OR b.deposit_required IS NOT FALSE OR b.pricing_snapshot->'reservation_deposit_policy'->>'required' IS DISTINCT FROM 'false'
   OR b.payment_status IS DISTINCT FROM 'unpaid' OR b.payment_method IS DISTINCT FROM 'manual_transfer' THEN
   RAISE EXCEPTION 'BOOKING_NOT_READY_FOR_NO_DEPOSIT_TRANSFER' USING ERRCODE='55000'; END IF;
 amount:=b.total_price;
 IF amount IS NULL OR amount::text IN ('NaN','Infinity','-Infinity') OR amount<=0
   OR amount<>round(amount,2) OR amount*100<>p_expected_amount_minor THEN
   RAISE EXCEPTION 'TRANSFER_SETTLEMENT_AMOUNT_CHANGED' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM private.booking_money_movements WHERE booking_id=b.id)
   OR EXISTS(SELECT 1 FROM public.shift_payments WHERE booking_id=b.id) THEN
   RAISE EXCEPTION 'TRANSFER_SETTLEMENT_REQUIRES_RECONCILIATION' USING ERRCODE='55000'; END IF;
 SELECT * INTO payment FROM public.payments WHERE booking_id=b.id FOR UPDATE;
 IF FOUND AND (payment.status='completed' OR payment.payout_id IS NOT NULL OR payment.lounge_id IS DISTINCT FROM b.lounge_id) THEN
   RAISE EXCEPTION 'TRANSFER_SETTLEMENT_REQUIRES_RECONCILIATION' USING ERRCODE='55000'; END IF;
 rate:=private.platform_commission_rate();
 IF rate IS NULL OR rate::text IN ('NaN','Infinity','-Infinity') OR rate NOT BETWEEN 0 AND 1 THEN
   RAISE EXCEPTION 'INVALID_COMMISSION_POLICY' USING ERRCODE='55000'; END IF;
 commission:=round(amount*rate,2);
 INSERT INTO private.cash_collection_context(transaction_id,booking_id) VALUES(txid_current(),b.id) ON CONFLICT DO NOTHING;
 INSERT INTO public.payments(booking_id,user_id,lounge_id,amount,commission_rate,commission,net_to_lounge,payment_method,status,paid_at,
   discount_amount,discount_percentage,discount_reason,discount_approved_by)
 VALUES(b.id,b.user_id,b.lounge_id,amount,rate,commission,amount-commission,'manual_transfer','completed',now(),
   COALESCE(b.discount_amount,0),COALESCE(b.discount_percentage,0),b.discount_reason,b.discount_approved_by)
 ON CONFLICT(booking_id) DO UPDATE SET amount=EXCLUDED.amount,commission_rate=EXCLUDED.commission_rate,
   commission=EXCLUDED.commission,net_to_lounge=EXCLUDED.net_to_lounge,payment_method=EXCLUDED.payment_method,
   status=EXCLUDED.status,paid_at=EXCLUDED.paid_at,discount_amount=EXCLUDED.discount_amount,
   discount_percentage=EXCLUDED.discount_percentage,discount_reason=EXCLUDED.discount_reason,discount_approved_by=EXCLUDED.discount_approved_by
 RETURNING * INTO payment;
 INSERT INTO public.shift_payments(shift_id,lounge_id,booking_id,payment_method,category,amount,paid_at)
 VALUES(p_shift_id,b.lounge_id,b.id,'manual_transfer','gaming_time',amount,now()) RETURNING id INTO shift_payment;
 INSERT INTO private.booking_money_movements(operation_id,booking_id,payment_id,lounge_id,shift_id,shift_payment_id,
   movement_type,collection_purpose,payment_method,amount_minor,commission_minor,funds_holder,evidence_reference,verified_by)
 VALUES(p_operation_id,b.id,payment.id,b.lounge_id,p_shift_id,shift_payment,'collection','settlement','manual_transfer',
   p_expected_amount_minor,(commission*100)::bigint,'lounge',btrim(p_evidence_reference),actor) RETURNING id INTO movement;
 UPDATE public.bookings SET payment_status='paid',updated_at=now() WHERE id=b.id;
 DELETE FROM private.cash_collection_context WHERE transaction_id=txid_current() AND booking_id=b.id;
 RETURN jsonb_build_object('booking_id',b.id,'shift_id',p_shift_id,'operation_id',p_operation_id,
   'movement_id',movement,'collected_minor',p_expected_amount_minor,'replayed',false);
END $body$;
REVOKE ALL ON FUNCTION public.verify_booking_no_deposit_transfer(uuid,uuid,uuid,text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.verify_booking_no_deposit_transfer(uuid,uuid,uuid,text,bigint) TO authenticated;
COMMIT;
