BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
-- Add only canonical booking data to existing authorized projections. Keep all
-- signatures, scope guards, pagination and existing response fields unchanged.
DO $patch$
DECLARE signature text; s text; pattern text:=$pattern$jsonb_build_object\(\s*'id', b.id,$pattern$;
BEGIN
 FOREACH signature IN ARRAY ARRAY[
   'public.get_live_bookings_with_items(uuid)',
   'public.get_all_bookings_admin(uuid,text,integer,integer,text,text,date)',
   'public.get_lounge_bookings_page(uuid,integer,integer)'] LOOP
   s:=pg_get_functiondef(signature::regprocedure);
   IF (SELECT count(*) FROM regexp_matches(s,pattern,'g'))<>1 THEN
     RAISE EXCEPTION 'ACTIVITY_OPERATIONAL_READ_PREIMAGE_MISMATCH: %',signature; END IF;
   s:=regexp_replace(s,pattern,$new$jsonb_build_object(
     'deposit_required',b.deposit_required,'deposit_paid',b.deposit_paid,'deposit_amount',b.deposit_amount,
     'confirmation_status',b.confirmation_status,'selected_activity_id',b.selected_activity_id,
     'pricing_snapshot',b.pricing_snapshot) || jsonb_build_object('id', b.id,$new$);
   EXECUTE s;
 END LOOP;
END $patch$;

-- Persist whether this booking actually agreed payment after play; do not infer
-- it from a missing deposit flag on historical or first-visit prepaid bookings.
DO $patch$
DECLARE s text; old text:=$old$jsonb_build_object('reservation_deposit_policy',$old$;
BEGIN
 s:=pg_get_functiondef('public.fn_validate_and_clamp_booking_price()'::regprocedure);
 IF position(old IN s)=0 THEN RAISE EXCEPTION 'ACTIVITY_POSTPAY_SNAPSHOT_PREIMAGE_MISMATCH'; END IF;
 EXECUTE replace(s,old,$new$jsonb_build_object('payment_after_play_allowed',
   (SELECT l.require_deposit_for_future IS FALSE AND
      (l.require_prepaid_first_time IS FALSE OR COALESCE((SELECT completed_bookings_count FROM public.profiles WHERE id=NEW.user_id),0)>0)
    FROM public.lounges l WHERE l.id=NEW.lounge_id), 'reservation_deposit_policy',$new$);
 s:=pg_get_functiondef('public.verify_booking_no_deposit_transfer(uuid,uuid,uuid,text,bigint)'::regprocedure);
 IF position('OR b.payment_status IS DISTINCT FROM ''unpaid''' IN s)=0 THEN RAISE EXCEPTION 'ACTIVITY_POSTPAY_SETTLEMENT_PREIMAGE_MISMATCH'; END IF;
 EXECUTE replace(s,'OR b.payment_status IS DISTINCT FROM ''unpaid''',
   'OR b.pricing_snapshot->>''payment_after_play_allowed'' IS DISTINCT FROM ''true'' OR b.payment_status IS DISTINCT FROM ''unpaid''');
END $patch$;
COMMIT;
