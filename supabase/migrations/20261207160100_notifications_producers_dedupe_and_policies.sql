-- Block 4 (N-05(b), N-06, N-12, N-18, N-21):
-- - N-05(b): Treat dashboard realtime request feed as the contract; stop writing unread
--            owner/staff rows into public.notifications from extension requests and
--            unconfirmed-booking alerts.
-- - N-06: Drop duplicate customer notification inserts from confirm_future_booking_request
--         so trg_single_booking_notifications (handle_booking_notifications) is the single
--         authoritative producer (also fixes N-21 Arabic-in-body_en bug).
-- - N-18: Wire silent customer events (booking completed) into handle_booking_notifications
--         with explicit metadata.event keys. (Shift pending approval is staff-only and covered
--         by dashboard realtime shifts feed under N-05(b).)
-- - N-12: Extend booking dedupe guard to all booking types (deriving fallback event when omitted)
--         and add general event dedupe guard for canteen, tournament, KYC, loyalty, payout, and staff events.
-- - N-21: Validate p_type in send_user_notification / send_topic_notification, tighten notifications
--         UPDATE policy to user_id = auth.uid() only, and document the staff SELECT policy.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- N-05(b): Stop writing unread owner/staff rows for pending booking extensions
-- Dashboard subscribes directly to public.bookings realtime updates.
CREATE OR REPLACE FUNCTION public.notify_pending_booking_extension()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  RETURN NEW;
END;
$function$;

-- N-05(b): Keep S-07 / S-16 validation & quote logic in request_booking_extension,
-- without writing unread owner/staff rows into public.notifications.
CREATE OR REPLACE FUNCTION public.request_booking_extension(
  p_booking_id uuid,
  p_requested_minutes integer
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_quote jsonb;
  v_extension_cost numeric := 0;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF p_requested_minutes IS NULL
     OR p_requested_minutes <= 0
     OR p_requested_minutes > 720 THEN
    RAISE EXCEPTION 'Invalid extension minutes' USING ERRCODE = '22023';
  END IF;

  SELECT b.*
  INTO v_booking
  FROM public.bookings AS b
  WHERE b.id = p_booking_id
    AND b.user_id = auth.uid()
    AND b.status = 'in_progress'::public.booking_status
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active booking not found for current user'
      USING ERRCODE = '42501';
  END IF;

  -- S-07: Open-time sessions do not have fixed-session extensions
  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    RAISE EXCEPTION 'OPEN_TIME_HAS_NO_EXTENSION' USING ERRCODE = '22023';
  END IF;

  IF COALESCE(v_booking.extension_status, 'none') = 'pending' THEN
    RAISE EXCEPTION 'Extension request already pending'
      USING ERRCODE = '55000';
  END IF;

  -- S-16: Compute authoritative server quote
  v_quote := private.booking_extension_quote(v_booking, p_requested_minutes);
  v_extension_cost := COALESCE((v_quote->>'extension_cost')::numeric, 0);

  UPDATE public.bookings
  SET extension_status = 'pending',
      requested_extension_minutes = p_requested_minutes,
      updated_at = now()
  WHERE id = p_booking_id;

  RETURN jsonb_build_object(
    'success', true,
    'booking_id', p_booking_id,
    'extension_status', 'pending',
    'requested_extension_minutes', p_requested_minutes,
    'extension_cost', v_extension_cost,
    'quote', v_quote
  );
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.request_booking_extension(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_booking_extension(uuid, integer) TO authenticated, service_role;

-- N-05(b): Mark unconfirmed approaching bookings via contact_alert_sent_at for the
-- dashboard realtime feed without inserting unread staff rows into public.notifications.
CREATE OR REPLACE FUNCTION public.check_and_alert_unconfirmed_future_bookings()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking record;
  v_alerted_count integer := 0;
BEGIN
  FOR v_booking IN
    SELECT b.id
    FROM public.bookings AS b
    JOIN public.lounges AS l ON l.id = b.lounge_id
    WHERE b.confirmation_status = 'pending_confirmation'
      AND b.contact_alert_sent_at IS NULL
      AND (b.date + b.start_time) <= (
        (now() AT TIME ZONE COALESCE(NULLIF(btrim(l.timezone), ''), 'Africa/Cairo'))
        + make_interval(mins => COALESCE(l.unconfirmed_alert_lead_minutes, 60))
      )
  LOOP
    UPDATE public.bookings
    SET contact_alert_sent_at = now(),
        updated_at = now()
    WHERE id = v_booking.id;

    v_alerted_count := v_alerted_count + 1;
  END LOOP;

  RETURN v_alerted_count;
END;
$function$;

-- N-06 & N-21: confirm_future_booking_request delegates customer notification to
-- trg_single_booking_notifications (handle_booking_notifications) so confirming or
-- rejecting a booking produces exactly one well-localized notification row.
CREATE OR REPLACE FUNCTION public.confirm_future_booking_request(
  p_booking_id uuid,
  p_action text,
  p_notes text DEFAULT NULL::text
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_lounge public.lounges%ROWTYPE;
  v_shift_id uuid;
  v_action text := lower(btrim(COALESCE(p_action, '')));
  v_deposit_amount numeric := 0;
  v_deposit_required boolean := false;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF v_action NOT IN ('confirm', 'reject') THEN
    RAISE EXCEPTION 'Invalid action: must be confirm or reject' USING ERRCODE = '22023';
  END IF;

  SELECT b.* INTO v_booking
  FROM public.bookings b
  WHERE b.id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found' USING ERRCODE = 'P0002';
  END IF;

  IF NOT public.is_super_admin()
     AND NOT public.has_lounge_permission(v_booking.lounge_id, 'bookings_create')
     AND NOT public.has_lounge_permission(v_booking.lounge_id, 'billing_checkout') THEN
    RAISE EXCEPTION 'Not authorized to moderate booking requests for this lounge' USING ERRCODE = '42501';
  END IF;

  IF v_booking.confirmation_status <> 'pending_confirmation' THEN
    RAISE EXCEPTION 'Booking is already moderated with status: %', v_booking.confirmation_status
      USING ERRCODE = '55000';
  END IF;

  SELECT l.* INTO v_lounge FROM public.lounges l WHERE l.id = v_booking.lounge_id;

  IF v_action = 'confirm' THEN
    SELECT s.id INTO v_shift_id
    FROM public.shifts s
    WHERE s.lounge_id = v_booking.lounge_id
      AND s.status = 'open'
      AND s.closed_at IS NULL
    ORDER BY s.opened_at DESC
    LIMIT 1
    FOR SHARE;

    IF v_shift_id IS NULL THEN
      RAISE EXCEPTION 'Cannot confirm request: An open shift is required in the lounge to accept bookings'
        USING ERRCODE = '55000';
    END IF;

    IF EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.room_id = v_booking.room_id
        AND b.id <> v_booking.id
        AND b.confirmation_status = 'confirmed'
        AND b.status IN ('upcoming'::public.booking_status, 'in_progress'::public.booking_status)
        AND b.booking_period && v_booking.booking_period
    ) THEN
      RAISE EXCEPTION 'Room slot conflict: another confirmed booking now occupies this time'
        USING ERRCODE = '55000';
    END IF;

    IF COALESCE((v_booking.pricing_snapshot->'reservation_deposit_policy'->>'required')::boolean, v_lounge.require_deposit_for_future, false) IS TRUE THEN
      v_deposit_required := true;
      v_deposit_amount := private.reservation_deposit_amount(
        v_booking.total_price,
        true,
        COALESCE((v_booking.pricing_snapshot->'reservation_deposit_policy'->>'percentage')::integer, v_lounge.future_deposit_percentage, 20)
      );
    END IF;

    UPDATE public.bookings
    SET confirmation_status = 'confirmed',
        status = 'upcoming'::public.booking_status,
        shift_id = v_shift_id,
        approved_at = now(),
        approved_by = auth.uid(),
        deposit_required = v_deposit_required,
        deposit_amount = v_deposit_amount,
        updated_at = now()
    WHERE id = p_booking_id;

    RETURN jsonb_build_object(
      'success', true,
      'booking_id', p_booking_id,
      'confirmation_status', 'confirmed',
      'deposit_required', v_deposit_required,
      'deposit_amount', v_deposit_amount,
      'shift_id', v_shift_id
    );
  ELSE
    UPDATE public.bookings
    SET confirmation_status = 'rejected_by_lounge',
        status = 'rejected'::public.booking_status,
        cancellation_reason = COALESCE(p_notes, 'اعتذرت الصالة عن قبول الحجز في هذا التوقيت'),
        cancelled_at = now(),
        cancelled_by = auth.uid(),
        updated_at = now()
    WHERE id = p_booking_id;

    RETURN jsonb_build_object(
      'success', true,
      'booking_id', p_booking_id,
      'confirmation_status', 'rejected_by_lounge'
    );
  END IF;
END;
$function$;

-- N-06, N-18, N-21: Authoritative customer booking lifecycle notification trigger
CREATE OR REPLACE FUNCTION public.handle_booking_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_lounge_name_ar text;
  v_lounge_name_en text;
  v_actor_type text;
  v_title_ar text;
  v_title_en text;
  v_body_ar text;
  v_body_en text;
BEGIN
  IF NEW.user_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT
    COALESCE(NULLIF(l.name_ar, ''), NULLIF(l.name, ''), 'الصالة'),
    COALESCE(NULLIF(l.name_en, ''), NULLIF(l.name, ''), 'the lounge')
  INTO v_lounge_name_ar, v_lounge_name_en
  FROM public.lounges AS l
  WHERE l.id = NEW.lounge_id;

  v_lounge_name_ar := COALESCE(v_lounge_name_ar, 'الصالة');
  v_lounge_name_en := COALESCE(v_lounge_name_en, 'the lounge');

  IF TG_OP = 'INSERT' THEN
    v_title_ar := 'طلب الحجز وصل!';
    v_title_en := 'Booking Request Received!';
    v_body_ar := 'طلبك في ' || v_lounge_name_ar || ' وصل، مستني موافقة الإدارة';
    v_body_en := 'Your request at ' || v_lounge_name_en || ' was received, waiting for approval.';

    INSERT INTO public.notifications (
      user_id, lounge_id, title, body, title_ar, title_en, body_ar, body_en,
      type, is_read, metadata, created_at
    ) VALUES (
      NEW.user_id, NEW.lounge_id, v_title_ar, v_body_ar,
      v_title_ar, v_title_en, v_body_ar, v_body_en,
      'booking', false,
      jsonb_build_object(
        'booking_id', NEW.id,
        'lounge_id', NEW.lounge_id,
        'status', NEW.status::text,
        'event', 'booking_created'
      ),
      now()
    );

  ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
    IF NEW.status = 'upcoming'::public.booking_status THEN
      v_title_ar := 'تم قبول حجزك! 🎉';
      v_title_en := 'Booking Accepted! 🎉';
      v_body_ar := 'وافق صاحب الصالة على طلب حجزك في ' || v_lounge_name_ar || '.';
      v_body_en := 'Your booking at ' || v_lounge_name_en || ' has been approved.';

      INSERT INTO public.notifications (
        user_id, lounge_id, title, body, title_ar, title_en, body_ar, body_en,
        type, is_read, metadata, created_at
      ) VALUES (
        NEW.user_id, NEW.lounge_id, v_title_ar, v_body_ar,
        v_title_ar, v_title_en, v_body_ar, v_body_en,
        'booking_confirmed', false,
        jsonb_build_object(
          'booking_id', NEW.id,
          'lounge_id', NEW.lounge_id,
          'status', NEW.status::text,
          'event', 'booking_approved'
        ),
        now()
      );

    ELSIF NEW.status = 'completed'::public.booking_status THEN
      -- N-18: Session completed customer notification
      v_title_ar := 'انتهت جلستك بنجاح';
      v_title_en := 'Session Completed';
      v_body_ar := 'شكراً لزيارتك ' || v_lounge_name_ar || '! نتمنى أن تكون استمتعت بوقتك.';
      v_body_en := 'Thanks for visiting ' || v_lounge_name_en || '! We hope you enjoyed your session.';

      INSERT INTO public.notifications (
        user_id, lounge_id, title, body, title_ar, title_en, body_ar, body_en,
        type, is_read, metadata, created_at
      ) VALUES (
        NEW.user_id, NEW.lounge_id, v_title_ar, v_body_ar,
        v_title_ar, v_title_en, v_body_ar, v_body_en,
        'booking_completed', false,
        jsonb_build_object(
          'booking_id', NEW.id,
          'lounge_id', NEW.lounge_id,
          'status', NEW.status::text,
          'event', 'booking_completed'
        ),
        now()
      );

    ELSIF NEW.status IN (
      'cancelled'::public.booking_status,
      'rejected'::public.booking_status
    ) THEN
      v_actor_type := CASE
        WHEN auth.uid() = NEW.user_id THEN 'user'
        WHEN auth.uid() IS NULL THEN 'system'
        ELSE 'admin'
      END;

      IF NEW.status = 'cancelled'::public.booking_status AND v_actor_type = 'user' THEN
        v_title_ar := 'تم إلغاء حجزك بنجاح';
        v_title_en := 'Booking Cancelled Successfully';
        v_body_ar := 'تم إلغاء حجزك بنجاح. نأمل أن نراك مرة أخرى.';
        v_body_en := 'Your booking was cancelled successfully. We hope to see you again.';
      ELSIF v_actor_type = 'system' THEN
        v_title_ar := 'تم إلغاء الحجز تلقائيًا';
        v_title_en := 'Booking Cancelled Automatically';
        v_body_ar := 'تم إلغاء حجزك تلقائيًا بسبب انتهاء مهلة الحجز.';
        v_body_en := 'Your booking was cancelled automatically because the booking time limit expired.';
      ELSIF NEW.status = 'rejected'::public.booking_status THEN
        v_title_ar := 'لم تتم الموافقة على حجزك';
        v_title_en := 'Booking Not Approved';
        v_body_ar := 'نأسف، لم تتم الموافقة على حجزك من قبل إدارة الصالة.';
        v_body_en := 'Sorry, your booking was not approved by the lounge management.';
      ELSE
        v_title_ar := 'نأسف، تم إلغاء حجزك';
        v_title_en := 'Booking Cancelled by Management';
        v_body_ar := 'نأسف، تم إلغاء حجزك من قبل إدارة الصالة في ' || v_lounge_name_ar || '.';
        v_body_en := 'Sorry, your booking at ' || v_lounge_name_en || ' was cancelled by the lounge management.';
      END IF;

      INSERT INTO public.notifications (
        user_id, lounge_id, title, body, title_ar, title_en, body_ar, body_en,
        type, is_read, metadata, created_at
      ) VALUES (
        NEW.user_id, NEW.lounge_id, v_title_ar, v_body_ar,
        v_title_ar, v_title_en, v_body_ar, v_body_en,
        CASE WHEN NEW.status = 'rejected'::public.booking_status THEN 'booking_rejected' ELSE 'booking_cancelled' END,
        false,
        jsonb_build_object(
          'booking_id', NEW.id,
          'lounge_id', NEW.lounge_id,
          'status', NEW.status::text,
          'event', 'booking_status_changed',
          'cancellation_source', v_actor_type
        ),
        now()
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

-- N-12: Harden booking dedupe guard across all booking notification types and
-- normalize/derive a fallback event key when a booking producer omits metadata.event.
CREATE OR REPLACE FUNCTION public.guard_duplicate_booking_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_booking_id text;
  v_event text;
  v_status text;
  v_source text;
  v_scheduled_for text;
  v_lock_key text;
BEGIN
  IF NEW.user_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF NEW.type NOT IN (
    'booking',
    'booking_status',
    'booking_confirmed',
    'booking_rejected',
    'booking_cancelled',
    'booking_completed',
    'booking_reminder',
    'booking_no_show',
    'booking_extension_approved',
    'booking_extension_rejected'
  ) THEN
    RETURN NEW;
  END IF;

  v_booking_id := NULLIF(NEW.metadata->>'booking_id', '');
  IF v_booking_id IS NULL THEN
    RETURN NEW;
  END IF;

  v_event := COALESCE(
    NULLIF(NEW.metadata->>'event', ''),
    NULLIF(NEW.metadata->>'reminder_key', ''),
    NULLIF(NEW.metadata->>'alert_kind', ''),
    NEW.type
  );

  -- Ensure every booking notification carries an explicit metadata.event key
  IF NULLIF(NEW.metadata->>'event', '') IS NULL THEN
    NEW.metadata := COALESCE(NEW.metadata, '{}'::jsonb) || jsonb_build_object('event', v_event);
  END IF;

  v_status := COALESCE(NEW.metadata->>'status', '');
  v_source := COALESCE(NEW.metadata->>'cancellation_source', '');
  v_scheduled_for := COALESCE(NEW.metadata->>'scheduled_for', '');
  v_lock_key :=
    NEW.user_id::text
    || ':booking:'
    || v_booking_id
    || ':'
    || v_event
    || ':'
    || v_status
    || ':'
    || v_source
    || ':'
    || v_scheduled_for;

  PERFORM pg_advisory_xact_lock(hashtext(v_lock_key));

  IF EXISTS (
    SELECT 1
    FROM public.notifications AS n
    WHERE n.user_id = NEW.user_id
      AND n.metadata->>'booking_id' = v_booking_id
      AND COALESCE(n.metadata->>'event', n.type) = v_event
      AND COALESCE(n.metadata->>'status', '') = v_status
      AND COALESCE(n.metadata->>'cancellation_source', '') = v_source
      AND COALESCE(n.metadata->>'scheduled_for', '') = v_scheduled_for
      AND n.created_at >= now() - interval '5 minutes'
  ) THEN
    RETURN NULL;
  END IF;

  RETURN NEW;
END;
$function$;

-- N-12: General dedupe guard for non-booking producers (canteen, tournament, KYC, loyalty, payout, service_call, staff)
CREATE OR REPLACE FUNCTION public.guard_duplicate_event_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_event text;
  v_entity_id text;
  v_lock_key text;
BEGIN
  IF NEW.user_id IS NULL THEN
    RETURN NEW;
  END IF;

  -- Booking and offer types have their own dedicated guards
  IF NEW.type IN (
    'booking',
    'booking_status',
    'booking_confirmed',
    'booking_rejected',
    'booking_cancelled',
    'booking_completed',
    'booking_reminder',
    'booking_no_show',
    'booking_extension_approved',
    'booking_extension_rejected',
    'offer'
  ) THEN
    RETURN NEW;
  END IF;

  v_event := NULLIF(NEW.metadata->>'event', '');
  IF v_event IS NULL THEN
    RETURN NEW;
  END IF;

  v_entity_id := COALESCE(
    NULLIF(NEW.metadata->>'order_id', ''),
    NULLIF(NEW.metadata->>'tournament_id', ''),
    NULLIF(NEW.metadata->>'match_id', ''),
    NULLIF(NEW.metadata->>'payout_id', ''),
    NULLIF(NEW.metadata->>'service_call_id', ''),
    NULLIF(NEW.metadata->>'shift_id', ''),
    NULLIF(NEW.metadata->>'kyc_id', ''),
    NULLIF(NEW.metadata->>'booking_id', ''),
    NULLIF(NEW.metadata->>'entity_id', ''),
    ''
  );

  v_lock_key :=
    NEW.user_id::text
    || ':event:'
    || NEW.type
    || ':'
    || v_event
    || ':'
    || v_entity_id;

  PERFORM pg_advisory_xact_lock(hashtext(v_lock_key));

  IF EXISTS (
    SELECT 1
    FROM public.notifications AS n
    WHERE n.user_id = NEW.user_id
      AND n.type = NEW.type
      AND n.metadata->>'event' = v_event
      AND COALESCE(
        NULLIF(n.metadata->>'order_id', ''),
        NULLIF(n.metadata->>'tournament_id', ''),
        NULLIF(n.metadata->>'match_id', ''),
        NULLIF(n.metadata->>'payout_id', ''),
        NULLIF(n.metadata->>'service_call_id', ''),
        NULLIF(n.metadata->>'shift_id', ''),
        NULLIF(n.metadata->>'kyc_id', ''),
        NULLIF(n.metadata->>'booking_id', ''),
        NULLIF(n.metadata->>'entity_id', ''),
        ''
      ) = v_entity_id
      AND n.created_at >= now() - interval '5 minutes'
  ) THEN
    RETURN NULL;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_guard_duplicate_event_notification ON public.notifications;
CREATE TRIGGER trg_guard_duplicate_event_notification
  BEFORE INSERT ON public.notifications
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_duplicate_event_notification();

-- N-21: Validate p_type in super-admin notification senders & populate title/body cleanly
CREATE OR REPLACE FUNCTION public.send_user_notification(
  p_user_id uuid,
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_type text,
  p_metadata jsonb DEFAULT '{}'::jsonb
)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_notification_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;

  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'Target user is required' USING ERRCODE = '22023';
  END IF;

  IF NOT public.is_allowed_notification_type(p_type) THEN
    RAISE EXCEPTION 'INVALID_NOTIFICATION_TYPE: %', COALESCE(p_type, '<null>') USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles AS p WHERE p.id = p_user_id
  ) THEN
    RAISE EXCEPTION 'Target user not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.notifications (
    user_id,
    title,
    body,
    title_ar,
    title_en,
    body_ar,
    body_en,
    type,
    is_read,
    metadata
  )
  VALUES (
    p_user_id,
    COALESCE(NULLIF(p_title_ar, ''), p_title_en),
    COALESCE(NULLIF(p_body_ar, ''), p_body_en),
    p_title_ar,
    p_title_en,
    p_body_ar,
    p_body_en,
    p_type,
    false,
    COALESCE(p_metadata, '{}'::jsonb)
  )
  RETURNING id INTO v_notification_id;

  RETURN v_notification_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.send_topic_notification(
  p_topic_key text,
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_type text DEFAULT 'info'::text,
  p_metadata jsonb DEFAULT '{}'::jsonb
)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_count integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;

  IF NOT public.is_allowed_notification_type(p_type) THEN
    RAISE EXCEPTION 'INVALID_NOTIFICATION_TYPE: %', COALESCE(p_type, '<null>') USING ERRCODE = '22023';
  END IF;

  WITH inserted_rows AS (
    INSERT INTO public.notifications (
      user_id,
      title,
      body,
      title_ar,
      title_en,
      body_ar,
      body_en,
      type,
      is_read,
      metadata
    )
    SELECT
      p.id,
      COALESCE(NULLIF(p_title_ar, ''), p_title_en),
      COALESCE(NULLIF(p_body_ar, ''), p_body_en),
      p_title_ar,
      p_title_en,
      p_body_ar,
      p_body_en,
      p_type,
      false,
      jsonb_build_object('topic', p_topic_key) || COALESCE(p_metadata, '{}'::jsonb)
    FROM public.profiles AS p
    WHERE p.is_active = true
    RETURNING id
  )
  SELECT count(*) INTO v_count
  FROM inserted_rows;

  RETURN v_count;
END;
$function$;

CREATE OR REPLACE FUNCTION public.send_broadcast_notification(
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_type text,
  p_metadata jsonb DEFAULT '{}'::jsonb
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_inserted integer := 0;
  v_type text := COALESCE(NULLIF(btrim(p_type), ''), 'system');
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;

  IF NULLIF(btrim(COALESCE(p_title_ar, '')), '') IS NULL
     OR NULLIF(btrim(COALESCE(p_title_en, '')), '') IS NULL
     OR NULLIF(btrim(COALESCE(p_body_ar, '')), '') IS NULL
     OR NULLIF(btrim(COALESCE(p_body_en, '')), '') IS NULL THEN
    RAISE EXCEPTION 'BILINGUAL_NOTIFICATION_REQUIRED' USING ERRCODE = '22023';
  END IF;

  IF NOT public.is_allowed_notification_type(v_type) THEN
    RAISE EXCEPTION 'INVALID_NOTIFICATION_TYPE: %', v_type USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.notifications (
    user_id,
    title,
    body,
    title_ar,
    title_en,
    body_ar,
    body_en,
    type,
    is_read,
    metadata
  )
  SELECT
    p.id,
    p_title_ar,
    p_body_ar,
    p_title_ar,
    p_title_en,
    p_body_ar,
    p_body_en,
    v_type,
    false,
    COALESCE(p_metadata, '{}'::jsonb)
  FROM public.profiles AS p
  WHERE COALESCE(p.is_active, true) IS TRUE
    AND COALESCE(p.is_banned, false) IS FALSE
    AND p.role = 'user';

  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  RETURN jsonb_build_object(
    'success', true,
    'recipient_count', v_inserted
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.send_broadcast_notification(
  text, text, text, text, text, jsonb
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_broadcast_notification(
  text, text, text, text, text, jsonb
) TO authenticated, service_role;

-- N-21: Tighten UPDATE policy so staff cannot mutate is_read on customer notifications,
-- and document the intentional staff SELECT policy.
DROP POLICY IF EXISTS "Staff can update lounge notifications" ON public.notifications;
DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
CREATE POLICY "Users can update own notifications"
  ON public.notifications
  FOR UPDATE
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

DO $policy_comment$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'notifications'
      AND policyname = 'Staff can view lounge notifications'
  ) THEN
    COMMENT ON POLICY "Staff can view lounge notifications" ON public.notifications IS
      'Intentional: lounge staff may view lounge-tagged notifications (including customer contact info in metadata) to follow up with customers.';
  END IF;
END;
$policy_comment$;

COMMIT;
