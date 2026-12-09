-- Wishlist follow (W-03): the dispatch gate, the producers, the good-slot scanner
-- and booking attribution.
--
-- Design in one paragraph: every wishlist notification goes through exactly one
-- function, private.wishlist_dispatch(). It is the only place that decides whether
-- a notification is allowed, and it is the only place that writes the ledger row.
-- Producers never insert into public.notifications directly, so the frequency and
-- priority rules cannot be bypassed by adding a producer later.
--
-- Cost: dispatch does at most six index lookups on wishlist_notification_events
-- (max(created_at), three counts, one rank, one handover probe), all covered by
-- idx_wishlist_events_* in the previous migration, and takes a per-user advisory
-- lock. It is O(1) in the size of the tables, not a scan.
--
-- Additive only. The one existing object this replaces is
-- public.is_allowed_notification_type(), widened by a single value so that
-- type = 'wishlist' is accepted. Widening a CHECK predicate cannot invalidate an
-- existing row, so the constraint is left NOT revalidated and no table scan runs.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

CREATE SCHEMA IF NOT EXISTS private;

-- ---------------------------------------------------------------------------
-- W-03(a): accept type = 'wishlist'
-- ---------------------------------------------------------------------------
-- Replacing the function body is enough: notifications_type_check calls this
-- function per inserted row, so the new value is accepted immediately. The
-- constraint is deliberately not dropped and revalidated -- revalidation would
-- scan the whole notifications table for no benefit.
CREATE OR REPLACE FUNCTION public.is_allowed_notification_type(p_type text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT p_type = ANY (ARRAY[
    'booking',
    'booking_status',
    'booking_no_show',
    'canteen',
    'service_call',
    'client_request',
    'booking_extension_approved',
    'booking_extension_rejected',
    'offer',
    'loyalty',
    'loyalty_points',
    'system',
    'kyc',
    'kyc_submitted',
    'kyc_approved',
    'kyc_rejected',
    'tournament',
    'tournament_payment',
    'tournament_match',
    'tournament_dispute',
    'tournament_waitlist_promoted',
    'tournament_cancelled',
    'tournament_prize',
    'payout',
    'staff_assigned',
    'shift_approved',
    'booking_confirmed',
    'booking_rejected',
    'booking_reminder',
    'booking_completed',
    'staff_action_required',
    'general',
    'booking_cancelled',
    'price_change',
    'info',
    'points_earned',
    'points_redeemed',
    'tier_upgraded',
    'tier_downgraded',
    'tournament_registered',
    'tournament_starting',
    'tournament_won',
    'waitlist_promoted',
    'package',
    'package_expiring',
    'winback',
    'group_invite',
    'group_update',
    'tournament_invite',
    'growth_insight',
    'staff_alert',
    'shift_pending_approval',
    -- W-03: wishlist / follow notifications. One type for all five kinds, with the
    -- specific kind carried in metadata.kind, so the whole feature can be counted
    -- with a single filter.
    'wishlist'
  ]::text[]);
$function$;

REVOKE ALL ON FUNCTION public.is_allowed_notification_type(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_allowed_notification_type(text)
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- W-03(b): priority ranks (decision D4)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_event_priority(p_kind text)
 RETURNS smallint
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT CASE p_kind
    WHEN 'good_slot' THEN 50::smallint
    WHEN 'offer' THEN 40::smallint
    WHEN 'room_type_free' THEN 30::smallint
    WHEN 'tournament' THEN 20::smallint
    WHEN 'lounge_open' THEN 10::smallint
    ELSE 0::smallint
  END;
$function$;

-- ---------------------------------------------------------------------------
-- W-03(c): is this kind enabled for this follow?
-- ---------------------------------------------------------------------------
-- No preference row means "followed with everything on" (decision D5), so absence
-- resolves to true. An unknown kind resolves to false, never to true.
CREATE OR REPLACE FUNCTION private.wishlist_follow_enabled(
  p_user_id uuid,
  p_lounge_id uuid,
  p_kind text
)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN p_kind NOT IN (
      'lounge_open', 'good_slot', 'offer', 'tournament', 'room_type_free'
    ) THEN false
    ELSE COALESCE(
      (
        SELECT p.notify_enabled AND CASE p_kind
          WHEN 'lounge_open' THEN p.notify_lounge_open
          WHEN 'good_slot' THEN p.notify_good_slot
          WHEN 'offer' THEN p.notify_offer
          WHEN 'tournament' THEN p.notify_tournament
          WHEN 'room_type_free' THEN p.notify_room_type
        END
        FROM public.lounge_follow_preferences AS p
        WHERE p.user_id = p_user_id
          AND p.lounge_id = p_lounge_id
      ),
      true
    )
  END;
$function$;

-- ---------------------------------------------------------------------------
-- W-03(d): quiet hours, 22:00-09:00 lounge-local (decision D4)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_in_quiet_hours(p_timezone text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_local time;
BEGIN
  -- A malformed timezone would raise here. Callers wrap the whole dispatch in an
  -- exception handler that warns and continues, so a bad timezone can never block
  -- a lounge, promotion, tournament or room update.
  v_local := (now() AT TIME ZONE COALESCE(NULLIF(btrim(p_timezone), ''), 'Africa/Cairo'))::time;
  RETURN v_local >= time '22:00' OR v_local < time '09:00';
END;
$function$;

-- ---------------------------------------------------------------------------
-- W-03(e): THE GATE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_dispatch(
  p_user_id uuid,
  p_lounge_id uuid,
  p_kind text,
  p_dedupe_key text,
  p_slot_start_at timestamp with time zone,
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_metadata jsonb DEFAULT '{}'::jsonb
)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_rank smallint;
  v_lounge public.lounges%ROWTYPE;
  v_outcome text;
  v_last_from_lounge timestamptz;
  v_lounge_week integer := 0;
  v_user_day integer := 0;
  v_user_week integer := 0;
  v_rank_60m smallint := 0;
  v_notification_id uuid;
BEGIN
  v_rank := private.wishlist_event_priority(p_kind);
  IF v_rank <= 0 THEN
    RETURN NULL;
  END IF;

  IF p_user_id IS NULL OR p_lounge_id IS NULL THEN
    RETURN NULL;
  END IF;

  -- Serialise per user. Two producers firing in the same instant must not both
  -- pass the caps. Same technique as the existing dedupe guards, scoped per user
  -- rather than per entity, because the caps are per user.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('wishlist:' || p_user_id::text, 0)
  );

  SELECT l.* INTO v_lounge
  FROM public.lounges AS l
  WHERE l.id = p_lounge_id;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  -- Not following is not a suppression, it is simply out of scope: no ledger row.
  IF NOT EXISTS (
    SELECT 1
    FROM public.favorites AS f
    WHERE f.user_id = p_user_id
      AND f.lounge_id = p_lounge_id
  ) THEN
    RETURN NULL;
  END IF;

  -- 1. The user's own switch (decision D6).
  IF NOT private.wishlist_follow_enabled(p_user_id, p_lounge_id, p_kind) THEN
    v_outcome := 'suppressed_preference';
  END IF;

  -- 2. The lounge is not live.
  IF v_outcome IS NULL
     AND (v_lounge.status IS DISTINCT FROM 'active'
          OR v_lounge.is_active IS NOT TRUE) THEN
    v_outcome := 'suppressed_preference';
  END IF;

  -- 3. Quiet hours.
  IF v_outcome IS NULL
     AND private.wishlist_in_quiet_hours(v_lounge.timezone) THEN
    v_outcome := 'suppressed_quiet_hours';
  END IF;

  -- 4. This exact thing was already sent, ever.
  IF v_outcome IS NULL
     AND EXISTS (
       SELECT 1
       FROM public.wishlist_notification_events AS e
       WHERE e.dedupe_key = p_dedupe_key
         AND e.outcome = 'sent'
     ) THEN
    v_outcome := 'suppressed_duplicate';
  END IF;

  -- 5. Frequency windows. Read once, all from the same partial index.
  IF v_outcome IS NULL THEN
    SELECT max(e.created_at)
    INTO v_last_from_lounge
    FROM public.wishlist_notification_events AS e
    WHERE e.user_id = p_user_id
      AND e.lounge_id = p_lounge_id
      AND e.outcome = 'sent';

    SELECT count(*)
    INTO v_lounge_week
    FROM public.wishlist_notification_events AS e
    WHERE e.user_id = p_user_id
      AND e.lounge_id = p_lounge_id
      AND e.outcome = 'sent'
      AND e.created_at >= now() - interval '7 days';

    SELECT count(*)
    INTO v_user_week
    FROM public.wishlist_notification_events AS e
    WHERE e.user_id = p_user_id
      AND e.outcome = 'sent'
      AND e.created_at >= now() - interval '7 days';

    -- The daily cap is a local calendar day at the lounge, not a rolling 24h:
    -- "three a day" means three before midnight, then the count resets.
    SELECT count(*)
    INTO v_user_day
    FROM public.wishlist_notification_events AS e
    WHERE e.user_id = p_user_id
      AND e.outcome = 'sent'
      AND e.created_at >= (
        pg_catalog.date_trunc(
          'day',
          now() AT TIME ZONE COALESCE(NULLIF(btrim(v_lounge.timezone), ''), 'Africa/Cairo')
        ) AT TIME ZONE COALESCE(NULLIF(btrim(v_lounge.timezone), ''), 'Africa/Cairo')
      );

    SELECT COALESCE(max(e.priority_rank), 0)
    INTO v_rank_60m
    FROM public.wishlist_notification_events AS e
    WHERE e.user_id = p_user_id
      AND e.outcome = 'sent'
      AND e.created_at >= now() - interval '60 minutes';
  END IF;

  IF v_outcome IS NULL
     AND v_last_from_lounge IS NOT NULL
     AND v_last_from_lounge > now() - interval '24 hours' THEN
    v_outcome := 'suppressed_frequency';
  END IF;

  IF v_outcome IS NULL AND v_lounge_week >= 3 THEN
    v_outcome := 'suppressed_frequency';
  END IF;

  IF v_outcome IS NULL AND v_user_day >= 3 THEN
    v_outcome := 'suppressed_frequency';
  END IF;

  IF v_outcome IS NULL AND v_user_week >= 10 THEN
    v_outcome := 'suppressed_frequency';
  END IF;

  -- 6. Priority arbitration (decision D4): equal or higher rank within 60 minutes
  --    wins, and the loser is dropped rather than queued.
  IF v_outcome IS NULL AND v_rank_60m >= v_rank THEN
    v_outcome := 'suppressed_priority';
  END IF;

  -- 7. Handover suppression (decision D7).
  IF v_outcome IS NULL
     AND EXISTS (
       SELECT 1
       FROM public.wishlist_notification_events AS e
       WHERE e.user_id = p_user_id
         AND e.lounge_id = p_lounge_id
         AND e.outcome = 'suppressed_handover'
         AND e.created_at >= now() - interval '14 days'
     ) THEN
    v_outcome := 'suppressed_handover';
  END IF;

  IF v_outcome IS NULL THEN
    INSERT INTO public.notifications (
      user_id,
      lounge_id,
      title,
      body,
      title_ar,
      title_en,
      body_ar,
      body_en,
      type,
      is_read,
      metadata,
      created_at
    )
    VALUES (
      p_user_id,
      p_lounge_id,
      p_title_ar,
      p_body_ar,
      p_title_ar,
      p_title_en,
      p_body_ar,
      p_body_en,
      'wishlist',
      false,
      COALESCE(p_metadata, '{}'::jsonb) || jsonb_build_object(
        'event', p_kind,
        'kind', p_kind,
        'lounge_id', p_lounge_id,
        'source', 'wishlist_follow'
      ),
      now()
    )
    RETURNING id INTO v_notification_id;

    -- The existing BEFORE INSERT guards on public.notifications can veto the row
    -- (they return NULL). A vetoed insert returns no id, and a 'sent' ledger row
    -- without a notification is a lie -- and would violate the ledger's own CHECK.
    IF v_notification_id IS NULL THEN
      v_outcome := 'suppressed_duplicate';
    ELSE
      v_outcome := 'sent';
    END IF;
  END IF;

  INSERT INTO public.wishlist_notification_events (
    user_id,
    lounge_id,
    event_kind,
    outcome,
    dedupe_key,
    notification_id,
    priority_rank,
    slot_start_at,
    metadata
  )
  VALUES (
    p_user_id,
    p_lounge_id,
    p_kind,
    v_outcome,
    p_dedupe_key,
    v_notification_id,
    v_rank,
    p_slot_start_at,
    COALESCE(p_metadata, '{}'::jsonb)
  )
  ON CONFLICT DO NOTHING;

  RETURN v_notification_id;
END;
$function$;

REVOKE ALL ON FUNCTION private.wishlist_dispatch(
  uuid, uuid, text, text, timestamp with time zone, text, text, text, text, jsonb
) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- W-03(f): fan out one event to every follower of a lounge
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_fanout(
  p_lounge_id uuid,
  p_kind text,
  p_dedupe_suffix text,
  p_slot_start_at timestamp with time zone,
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_metadata jsonb DEFAULT '{}'::jsonb,
  p_only_room_type text DEFAULT NULL
)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_follower record;
  v_sent integer := 0;
  v_dedupe_key text;
BEGIN
  v_dedupe_key := p_kind || ':' || p_lounge_id::text || ':' || p_dedupe_suffix;

  FOR v_follower IN
    SELECT f.user_id
    FROM public.favorites AS f
    WHERE f.lounge_id = p_lounge_id
      AND (
        p_only_room_type IS NULL
        OR EXISTS (
          SELECT 1
          FROM public.bookings AS b
          JOIN public.rooms AS r ON r.id = b.room_id
          WHERE b.user_id = f.user_id
            AND b.lounge_id = p_lounge_id
            AND r.room_type = p_only_room_type
            AND b.status IN (
              'completed'::public.booking_status,
              'in_progress'::public.booking_status,
              'upcoming'::public.booking_status
            )
        )
      )
  LOOP
    IF private.wishlist_dispatch(
         v_follower.user_id,
         p_lounge_id,
         p_kind,
         v_dedupe_key,
         p_slot_start_at,
         p_title_ar,
         p_title_en,
         p_body_ar,
         p_body_en,
         p_metadata
       ) IS NOT NULL THEN
      v_sent := v_sent + 1;
    END IF;
  END LOOP;

  RETURN v_sent;
END;
$function$;

REVOKE ALL ON FUNCTION private.wishlist_fanout(
  uuid, text, text, timestamp with time zone, text, text, text, text, jsonb, text
) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- W-03(g): producer — lounge opened, became active, changed hands, or went on offer
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_on_lounge_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_name_ar text;
  v_name_en text;
  v_local_date date;
  v_pct integer;
BEGIN
  -- A notification bug must never block a lounge update. Warn and continue.
  BEGIN
    v_name_ar := COALESCE(NULLIF(btrim(NEW.name_ar), ''), NULLIF(btrim(NEW.name), ''), 'الصالة');
    v_name_en := COALESCE(NULLIF(btrim(NEW.name_en), ''), NULLIF(btrim(NEW.name), ''), 'the lounge');
    v_local_date := (
      now() AT TIME ZONE COALESCE(NULLIF(btrim(NEW.timezone), ''), 'Africa/Cairo')
    )::date;

    -- D7: handover. Keep the follow, stay silent for 14 days, never announce it.
    IF NEW.owner_id IS DISTINCT FROM OLD.owner_id
       AND NEW.owner_id IS NOT NULL THEN
      INSERT INTO public.wishlist_notification_events (
        user_id, lounge_id, event_kind, outcome, dedupe_key, metadata
      )
      SELECT
        f.user_id,
        f.lounge_id,
        'handover',
        'suppressed_handover',
        'handover:' || f.lounge_id::text || ':'
          || NEW.owner_id::text || ':' || f.user_id::text,
        jsonb_build_object(
          'previous_owner_id', OLD.owner_id,
          'new_owner_id', NEW.owner_id
        )
      FROM public.favorites AS f
      WHERE f.lounge_id = NEW.id
      ON CONFLICT DO NOTHING;

      RETURN NEW;
    END IF;

    -- "It opens, or a new time slot appears" -- any transition into live and open.
    IF NEW.status = 'active'
       AND NEW.is_active IS TRUE
       AND NEW.is_open IS TRUE
       AND (
         OLD.status IS DISTINCT FROM NEW.status
         OR OLD.is_active IS DISTINCT FROM NEW.is_active
         OR OLD.is_open IS DISTINCT FROM NEW.is_open
       ) THEN
      PERFORM private.wishlist_fanout(
        NEW.id,
        'lounge_open',
        v_local_date::text,
        NULL,
        '«' || v_name_ar || '» فتحت',
        v_name_en || ' is open now',
        'تقدر تحجز دلوقتي في ' || v_name_ar,
        'You can book now at ' || v_name_en,
        jsonb_build_object('event', 'lounge_opened')
      );
    END IF;

    -- "There is an offer or a discount on hours for that day" (decision D3).
    v_pct := COALESCE(NEW.discount_percentage, 0);
    IF NEW.has_discount IS TRUE
       AND v_pct >= 15
       AND (NEW.discount_expires_at IS NULL OR NEW.discount_expires_at > now())
       AND (
         NEW.has_discount IS DISTINCT FROM OLD.has_discount
         OR NEW.discount_percentage IS DISTINCT FROM OLD.discount_percentage
       )
       -- D3: at most one offer notification per lounge per 7 days.
       AND NOT EXISTS (
         SELECT 1
         FROM public.wishlist_notification_events AS e
         WHERE e.lounge_id = NEW.id
           AND e.event_kind = 'offer'
           AND e.outcome = 'sent'
           AND e.created_at >= now() - interval '7 days'
       ) THEN
      PERFORM private.wishlist_fanout(
        NEW.id,
        'offer',
        'lounge_discount:' || v_pct::text || ':' || v_local_date::text,
        NULL,
        '«' || v_name_ar || '» عليها خصم ' || v_pct::text || '٪ على الساعة',
        v_name_en || ' has ' || v_pct::text || '% off the hourly rate',
        'الخصم ساري النهارده في ' || v_name_ar,
        'The discount is on today at ' || v_name_en,
        jsonb_build_object('event', 'lounge_discount', 'discount_percentage', v_pct)
      );
    END IF;

    RETURN NEW;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'wishlist_on_lounge_change failed for lounge %: %', NEW.id, SQLERRM;
      RETURN NEW;
  END;
END;
$function$;

DROP TRIGGER IF EXISTS trg_wishlist_lounge_change ON public.lounges;
CREATE TRIGGER trg_wishlist_lounge_change
  AFTER UPDATE ON public.lounges
  FOR EACH ROW
  EXECUTE FUNCTION private.wishlist_on_lounge_change();

-- ---------------------------------------------------------------------------
-- W-03(h): producer — a promotion is published
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_on_promotion()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_name_ar text;
  v_name_en text;
  v_pct integer;
  v_min_rate numeric;
  v_qualifies boolean := false;
BEGIN
  BEGIN
    IF NEW.lounge_id IS NULL OR NEW.is_active IS NOT TRUE OR NEW.archived_at IS NOT NULL THEN
      RETURN NEW;
    END IF;

    -- Only on the transition into active, not on every edit of an active row.
    IF TG_OP = 'UPDATE'
       AND OLD.is_active IS TRUE
       AND OLD.archived_at IS NULL THEN
      RETURN NEW;
    END IF;

    IF NEW.expires_at IS NOT NULL AND NEW.expires_at <= now() + interval '24 hours' THEN
      RETURN NEW;
    END IF;

    -- D3 thresholds.
    IF NEW.discount_type = 'percentage' AND COALESCE(NEW.discount_value, 0) >= 15 THEN
      v_qualifies := true;
      v_pct := NEW.discount_value::integer;
    ELSIF COALESCE(NEW.discount_value, 0) > 0 THEN
      SELECT min(COALESCE(r.hourly_rate_single, r.hourly_rate))
      INTO v_min_rate
      FROM public.rooms AS r
      WHERE r.lounge_id = NEW.lounge_id
        AND r.is_active IS TRUE
        AND r.status <> 'deleted';

      IF v_min_rate IS NOT NULL AND v_min_rate > 0
         AND NEW.discount_value >= v_min_rate * 0.15 THEN
        v_qualifies := true;
        v_pct := round((NEW.discount_value / v_min_rate) * 100)::integer;
      END IF;
    END IF;

    IF NOT v_qualifies THEN
      RETURN NEW;
    END IF;

    -- D3: at most one offer notification per lounge per 7 days.
    IF EXISTS (
      SELECT 1
      FROM public.wishlist_notification_events AS e
      WHERE e.lounge_id = NEW.lounge_id
        AND e.event_kind = 'offer'
        AND e.outcome = 'sent'
        AND e.created_at >= now() - interval '7 days'
    ) THEN
      RETURN NEW;
    END IF;

    SELECT
      COALESCE(NULLIF(btrim(l.name_ar), ''), NULLIF(btrim(l.name), ''), 'الصالة'),
      COALESCE(NULLIF(btrim(l.name_en), ''), NULLIF(btrim(l.name), ''), 'the lounge')
    INTO v_name_ar, v_name_en
    FROM public.lounges AS l
    WHERE l.id = NEW.lounge_id;

    v_name_ar := COALESCE(v_name_ar, 'الصالة');
    v_name_en := COALESCE(v_name_en, 'the lounge');

    PERFORM private.wishlist_fanout(
      NEW.lounge_id,
      'offer',
      'promo:' || NEW.id::text,
      NULL,
      '«' || v_name_ar || '» عليها خصم ' || v_pct::text || '٪ على الساعة',
      v_name_en || ' has ' || v_pct::text || '% off the hourly rate',
      'العرض ساري في ' || v_name_ar,
      'The offer is live at ' || v_name_en,
      jsonb_build_object(
        'event', 'promotion_published',
        'promo_id', NEW.id,
        'discount_percentage', v_pct
      )
    );

    RETURN NEW;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'wishlist_on_promotion failed for promotion %: %', NEW.id, SQLERRM;
      RETURN NEW;
  END;
END;
$function$;

DROP TRIGGER IF EXISTS trg_wishlist_promotion ON public.promotions;
CREATE TRIGGER trg_wishlist_promotion
  AFTER INSERT OR UPDATE ON public.promotions
  FOR EACH ROW
  EXECUTE FUNCTION private.wishlist_on_promotion();

-- ---------------------------------------------------------------------------
-- W-03(i): producer — a tournament is announced
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_on_tournament()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_name_ar text;
  v_name_en text;
  v_title_ar text;
  v_title_en text;
BEGIN
  BEGIN
    IF NEW.status NOT IN ('published', 'registration_open') THEN
      RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' AND OLD.status = NEW.status THEN
      RETURN NEW;
    END IF;

    SELECT
      COALESCE(NULLIF(btrim(l.name_ar), ''), NULLIF(btrim(l.name), ''), 'الصالة'),
      COALESCE(NULLIF(btrim(l.name_en), ''), NULLIF(btrim(l.name), ''), 'the lounge')
    INTO v_name_ar, v_name_en
    FROM public.lounges AS l
    WHERE l.id = NEW.lounge_id;

    v_title_ar := COALESCE(NULLIF(btrim(NEW.title_ar), ''), 'بطولة');
    v_title_en := COALESCE(NULLIF(btrim(NEW.title_en), ''), NULLIF(btrim(NEW.title_ar), ''), 'Tournament');

    PERFORM private.wishlist_fanout(
      NEW.lounge_id,
      'tournament',
      'tournament:' || NEW.id::text,
      NEW.tournament_starts_at,
      'بطولة جديدة في ' || COALESCE(v_name_ar, 'الصالة'),
      'New tournament at ' || COALESCE(v_name_en, 'the lounge'),
      v_title_ar || ' — التسجيل فتح في ' || COALESCE(v_name_ar, 'الصالة'),
      v_title_en || ' — registration is open at ' || COALESCE(v_name_en, 'the lounge'),
      jsonb_build_object(
        'event', 'tournament_announced',
        'tournament_id', NEW.id,
        'tournament_status', NEW.status
      )
    );

    RETURN NEW;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'wishlist_on_tournament failed for tournament %: %', NEW.id, SQLERRM;
      RETURN NEW;
  END;
END;
$function$;

DROP TRIGGER IF EXISTS trg_wishlist_tournament ON public.tournaments;
CREATE TRIGGER trg_wishlist_tournament
  AFTER INSERT OR UPDATE ON public.tournaments
  FOR EACH ROW
  EXECUTE FUNCTION private.wishlist_on_tournament();

-- ---------------------------------------------------------------------------
-- W-03(j): producer — a room of a type they like becomes free
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.wishlist_on_room_available()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_name_ar text;
  v_name_en text;
  v_room_ar text;
  v_room_en text;
  v_local_date date;
BEGIN
  BEGIN
    IF NEW.is_active IS NOT TRUE OR NEW.status <> 'available' THEN
      RETURN NEW;
    END IF;

    -- Only the transition into available, not every edit of an available room.
    IF TG_OP = 'UPDATE'
       AND OLD.is_available IS TRUE
       AND OLD.status = 'available' THEN
      RETURN NEW;
    END IF;

    SELECT
      COALESCE(NULLIF(btrim(l.name_ar), ''), NULLIF(btrim(l.name), ''), 'الصالة'),
      COALESCE(NULLIF(btrim(l.name_en), ''), NULLIF(btrim(l.name), ''), 'the lounge'),
      (now() AT TIME ZONE COALESCE(NULLIF(btrim(l.timezone), ''), 'Africa/Cairo'))::date
    INTO v_name_ar, v_name_en, v_local_date
    FROM public.lounges AS l
    WHERE l.id = NEW.lounge_id;

    v_room_ar := COALESCE(NULLIF(btrim(NEW.name_ar), ''), NULLIF(btrim(NEW.name), ''), 'غرفة');
    v_room_en := COALESCE(NULLIF(btrim(NEW.name_en), ''), NULLIF(btrim(NEW.name), ''), 'A room');

    PERFORM private.wishlist_fanout(
      NEW.lounge_id,
      'room_type_free',
      'room:' || NEW.id::text || ':' || v_local_date::text,
      NULL,
      '«' || v_room_ar || '» فضيت في ' || COALESCE(v_name_ar, 'الصالة'),
      v_room_en || ' just freed up at ' || COALESCE(v_name_en, 'the lounge'),
      'تقدر تحجزها دلوقتي',
      'You can book it now',
      jsonb_build_object(
        'event', 'room_type_available',
        'room_id', NEW.id,
        'room_type', NEW.room_type
      ),
      NEW.room_type
    );

    RETURN NEW;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'wishlist_on_room_available failed for room %: %', NEW.id, SQLERRM;
      RETURN NEW;
  END;
END;
$function$;

DROP TRIGGER IF EXISTS trg_wishlist_room_available ON public.rooms;
CREATE TRIGGER trg_wishlist_room_available
  AFTER UPDATE ON public.rooms
  FOR EACH ROW
  EXECUTE FUNCTION private.wishlist_on_room_available();

-- ---------------------------------------------------------------------------
-- W-03(k): attribution — one AFTER INSERT trigger on public.bookings
-- ---------------------------------------------------------------------------
-- This is the only new trigger on a money-adjacent table. It never modifies the
-- booking; it only records that a wishlist notification for this user and lounge
-- went out within the attribution window before the booking was created.
--
-- Definition used: last-touch, windowed. The most recent 'sent' wishlist event for
-- this (user, lounge) within 7 days is credited. This over-counts bookings that
-- would have happened anyway; it is a directional measure, not a causal proof, and
-- the PR says so.
CREATE OR REPLACE FUNCTION private.attribute_wishlist_booking()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_event record;
BEGIN
  IF NEW.user_id IS NULL OR NEW.lounge_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT
    e.id,
    e.notification_id,
    e.event_kind,
    e.created_at
  INTO v_event
  FROM public.wishlist_notification_events AS e
  WHERE e.user_id = NEW.user_id
    AND e.lounge_id = NEW.lounge_id
    AND e.outcome = 'sent'
    AND e.created_at >= now() - interval '7 days'
  ORDER BY e.created_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.wishlist_booking_attributions (
    booking_id,
    notification_id,
    event_id,
    user_id,
    lounge_id,
    event_kind,
    hours_since_notification
  )
  VALUES (
    NEW.id,
    v_event.notification_id,
    v_event.id,
    NEW.user_id,
    NEW.lounge_id,
    v_event.event_kind,
    round(
      (extract(epoch FROM (now() - v_event.created_at)) / 3600.0)::numeric,
      2
    )
  )
  ON CONFLICT (booking_id) DO NOTHING;

  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    -- Attribution is measurement. It must never block a booking.
    RAISE WARNING 'attribute_wishlist_booking failed for booking %: %', NEW.id, SQLERRM;
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_attribute_wishlist_booking ON public.bookings;
CREATE TRIGGER trg_attribute_wishlist_booking
  AFTER INSERT ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION private.attribute_wishlist_booking();

-- ---------------------------------------------------------------------------
-- W-03(l): the good-slot scanner
-- ---------------------------------------------------------------------------
-- Runs on a schedule because "a slot became free" is a state change with no row
-- to hang a trigger on: nothing is written when a room simply stays unbooked.
--
-- Cost control, in order:
--   * only lounges that have at least one follower and are live and open;
--   * only the next 3 days;
--   * only the two hours of each user's habitual window (<= 2 hours per user);
--   * followers already notified by this lounge in 24h, or already at 3/day, are
--     excluded before the loop, not inside it;
--   * bookings are read once, set-based, restricted by lounge and a 5-day date
--     range that idx_bookings_lounge_date_room covers;
--   * the loop is capped at 200 candidates per run.
CREATE OR REPLACE FUNCTION private.scan_wishlist_good_slots()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_row record;
  v_sent integer := 0;
  v_slot_at timestamp with time zone;
  v_time_label text;
BEGIN
  FOR v_row IN
    WITH followed AS (
      SELECT
        f.user_id,
        f.lounge_id,
        l.timezone,
        l.opening_time,
        l.closing_time,
        COALESCE(NULLIF(btrim(l.name_ar), ''), NULLIF(btrim(l.name), ''), 'الصالة') AS name_ar,
        COALESCE(NULLIF(btrim(l.name_en), ''), NULLIF(btrim(l.name), ''), 'the lounge') AS name_en
      FROM public.favorites AS f
      JOIN public.lounges AS l ON l.id = f.lounge_id
      LEFT JOIN public.lounge_follow_preferences AS p
        ON p.user_id = f.user_id
       AND p.lounge_id = f.lounge_id
      WHERE l.status = 'active'
        AND l.is_active IS TRUE
        AND l.is_open IS TRUE
        AND COALESCE(p.notify_enabled, true) IS TRUE
        AND COALESCE(p.notify_good_slot, true) IS TRUE
    ),
    -- The user's habitual window: the modal two-hour bucket of their last 10
    -- bookings at this lounge. Fewer than 3 bookings there falls back to 18:00-22:00.
    preferred AS (
      SELECT user_id, lounge_id, hour_of_day
      FROM (
        SELECT
          b.user_id,
          b.lounge_id,
          ((extract(hour FROM b.start_time)::integer / 2) * 2) AS hour_of_day,
          row_number() OVER (
            PARTITION BY b.user_id, b.lounge_id
            ORDER BY count(*) DESC, max(b.created_at) DESC
          ) AS rn,
          count(*) AS booking_count
        FROM public.bookings AS b
        WHERE b.user_id IN (SELECT user_id FROM followed)
          AND b.status IN (
            'completed'::public.booking_status,
            'in_progress'::public.booking_status,
            'upcoming'::public.booking_status
          )
          AND b.created_at >= now() - interval '180 days'
        GROUP BY 1, 2, 3
      ) ranked
      WHERE rn = 1 AND booking_count >= 3
    ),
    target_hours AS (
      SELECT fd.user_id, fd.lounge_id, h.hour_of_day
      FROM followed AS fd
      JOIN preferred AS p
        ON p.user_id = fd.user_id
       AND p.lounge_id = fd.lounge_id
      CROSS JOIN LATERAL generate_series(p.hour_of_day, p.hour_of_day + 1) AS h(hour_of_day)
      UNION
      SELECT fd.user_id, fd.lounge_id, h.hour_of_day
      FROM followed AS fd
      LEFT JOIN preferred AS p
        ON p.user_id = fd.user_id
       AND p.lounge_id = fd.lounge_id
      CROSS JOIN generate_series(18, 21) AS h(hour_of_day)
      WHERE p.user_id IS NULL
    ),
    capacity AS (
      SELECT r.lounge_id, count(*) AS total_rooms
      FROM public.rooms AS r
      WHERE r.is_active IS TRUE
        AND r.status <> 'deleted'
        AND r.lounge_id IN (SELECT DISTINCT lounge_id FROM followed)
      GROUP BY 1
    ),
    occupancy AS (
      SELECT
        b.lounge_id,
        b.date,
        h.hour_of_day,
        count(DISTINCT b.room_id) AS booked_rooms
      FROM public.bookings AS b
      CROSS JOIN LATERAL generate_series(
        extract(hour FROM b.start_time)::integer,
        CASE
          WHEN b.end_time > b.start_time
            THEN extract(hour FROM b.end_time)::integer - 1
          ELSE 23
        END
      ) AS h(hour_of_day)
      WHERE b.lounge_id IN (SELECT DISTINCT lounge_id FROM followed)
        AND b.date >= (now() AT TIME ZONE 'UTC')::date - 1
        AND b.date <= (now() AT TIME ZONE 'UTC')::date + 4
        AND b.status IN (
          'pending'::public.booking_status,
          'upcoming'::public.booking_status,
          'in_progress'::public.booking_status,
          'completed'::public.booking_status
        )
      GROUP BY 1, 2, 3
    ),
    recent_user AS (
      SELECT e.user_id, count(*) AS sent_24h
      FROM public.wishlist_notification_events AS e
      WHERE e.outcome = 'sent'
        AND e.created_at >= now() - interval '1 day'
        AND e.user_id IN (SELECT user_id FROM followed)
      GROUP BY 1
    )
    SELECT
      th.user_id,
      th.lounge_id,
      fd.name_ar,
      fd.name_en,
      d.booking_date,
      th.hour_of_day,
      COALESCE(o.booked_rooms, 0) AS booked_rooms,
      c.total_rooms,
      (d.booking_date + make_interval(hours => th.hour_of_day)) AT TIME ZONE fd.timezone AS slot_at
    FROM target_hours AS th
    JOIN followed AS fd
      ON fd.user_id = th.user_id
     AND fd.lounge_id = th.lounge_id
    JOIN capacity AS c ON c.lounge_id = th.lounge_id
    CROSS JOIN LATERAL (
      SELECT (now() AT TIME ZONE fd.timezone)::date + gs AS booking_date
      FROM generate_series(0, 2) AS d(gs)
    ) AS d
    LEFT JOIN occupancy AS o
      ON o.lounge_id = th.lounge_id
     AND o.date = d.booking_date
     AND o.hour_of_day = th.hour_of_day
    LEFT JOIN recent_user AS ru ON ru.user_id = th.user_id
    WHERE c.total_rooms > 0
      -- a room is free
      AND COALESCE(o.booked_rooms, 0) < c.total_rooms
      -- and the hour is scarce, not empty (decision D2). This is what stops a
      -- dormant lounge from generating "we are empty, come back" noise.
      AND COALESCE(o.booked_rooms, 0)::numeric / c.total_rooms >= 0.6
      -- inside opening hours, overnight handled; no restriction when unset
      AND (
        fd.opening_time IS NULL
        OR fd.closing_time IS NULL
        OR (
          CASE
            WHEN fd.closing_time > fd.opening_time THEN
              th.hour_of_day >= extract(hour FROM fd.opening_time)::integer
              AND th.hour_of_day < extract(hour FROM fd.closing_time)::integer
            ELSE
              th.hour_of_day >= extract(hour FROM fd.opening_time)::integer
              OR th.hour_of_day < extract(hour FROM fd.closing_time)::integer
          END
        )
      )
      -- bookable lead time: not already gone, not too far out
      AND ((d.booking_date + make_interval(hours => th.hour_of_day)) AT TIME ZONE fd.timezone)
            > now() + interval '45 minutes'
      AND ((d.booking_date + make_interval(hours => th.hour_of_day)) AT TIME ZONE fd.timezone)
            < now() + interval '72 hours'
      -- pre-filter, so the loop is not spent on people the gate will drop anyway
      AND NOT EXISTS (
        SELECT 1
        FROM public.wishlist_notification_events AS e
        WHERE e.user_id = th.user_id
          AND e.lounge_id = th.lounge_id
          AND e.outcome = 'sent'
          AND e.created_at >= now() - interval '24 hours'
      )
      AND COALESCE(ru.sent_24h, 0) < 3
    ORDER BY
      (COALESCE(o.booked_rooms, 0)::numeric / c.total_rooms) DESC,
      slot_at ASC
    LIMIT 200
  LOOP
    v_slot_at := v_row.slot_at;
    v_time_label := to_char(v_row.hour_of_day, 'FM00') || ':00';

    IF private.wishlist_dispatch(
         v_row.user_id,
         v_row.lounge_id,
         'good_slot',
         'good_slot:' || v_row.lounge_id::text || ':'
           || v_row.booking_date::text || ':' || v_row.hour_of_day::text,
         v_slot_at,
         '«' || v_row.name_ar || '» فيها فاضي ' || v_time_label || ' النهارده',
         v_row.name_en || ' has a free room at ' || v_time_label || ' today',
         'احجز قبل ما يتملى',
         'Book before it goes',
         jsonb_build_object(
           'event', 'good_slot_available',
           'slot_start_at', v_slot_at,
           'free_rooms', v_row.total_rooms - v_row.booked_rooms
         )
       ) IS NOT NULL THEN
      v_sent := v_sent + 1;
    END IF;
  END LOOP;

  RETURN v_sent;
EXCEPTION
  WHEN OTHERS THEN
    RAISE WARNING 'scan_wishlist_good_slots failed: %', SQLERRM;
    RETURN v_sent;
END;
$function$;

REVOKE ALL ON FUNCTION private.scan_wishlist_good_slots() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- W-03(m): schedule the scanner
-- ---------------------------------------------------------------------------
DO $schedule$
DECLARE
  v_job_id bigint;
BEGIN
  IF to_regclass('cron.job') IS NULL THEN
    RAISE NOTICE 'pg_cron not available; wishlist good-slot scanner not scheduled';
    RETURN;
  END IF;

  FOR v_job_id IN
    SELECT jobid FROM cron.job WHERE jobname = 'playspot-wishlist-good-slots'
  LOOP
    PERFORM cron.unschedule(v_job_id);
  END LOOP;

  PERFORM cron.schedule(
    'playspot-wishlist-good-slots',
    '*/30 * * * *',
    'SELECT private.scan_wishlist_good_slots()'
  );
END;
$schedule$;

COMMIT;
