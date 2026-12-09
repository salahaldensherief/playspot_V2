-- Wishlist follow (W-04): the client contract.
--
-- Reads that join or aggregate are RPCs, matching get_notifications_page and
-- discover_lounges. Writes go through RPCs too, because every preference change has
-- to leave an audit line (decision D6) and a SECURITY DEFINER function is the only
-- way to do both atomically.
--
-- Every function here: SECURITY DEFINER, SET search_path TO '', resolves the actor
-- from auth.uid() and never trusts a user id from the caller.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- ---------------------------------------------------------------------------
-- W-04(a): the wishlist screen
-- ---------------------------------------------------------------------------
-- Returns the followed lounges in follow order, each with the price and promotions
-- shape discover_lounges already produces so LoungeModel.fromJson parses it
-- unchanged, plus followed_at and the effective preferences.
--
-- A lounge that is no longer active stays in the list (D7) but is returned as a
-- reduced object: id, names, image, location, rating, open/closed, status. Its full
-- row is not exposed through this path, because lounges_public_read_active only
-- grants authenticated users the full row for active lounges and this function is
-- SECURITY DEFINER and would otherwise bypass that.
CREATE OR REPLACE FUNCTION public.get_my_wishlist(
  p_limit integer DEFAULT 50,
  p_offset integer DEFAULT 0
)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
  v_items jsonb;
  v_total bigint;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  SELECT count(*) INTO v_total
  FROM public.favorites AS f
  WHERE f.user_id = v_uid;

  SELECT COALESCE(jsonb_agg(page.item ORDER BY page.ord), '[]'::jsonb)
  INTO v_items
  FROM (
    SELECT
      row_number() OVER (
        ORDER BY f.created_at DESC NULLS LAST, f.id DESC
      ) AS ord,
      (
        CASE
          WHEN l.status = 'active' AND l.is_active IS TRUE THEN to_jsonb(l)
          ELSE jsonb_build_object(
            'id', l.id,
            'name', l.name,
            'name_ar', l.name_ar,
            'name_en', l.name_en,
            'image_url', l.image_url,
            'city', l.city,
            'location', l.location,
            'rating', l.rating,
            'total_reviews', l.total_reviews,
            'is_open', l.is_open,
            'status', l.status,
            'is_active', l.is_active,
            'opening_time', l.opening_time,
            'closing_time', l.closing_time,
            'has_discount', false,
            'discount_percentage', 0
          )
        END
      ) || jsonb_build_object(
        'price_per_hour', COALESCE(
          (
            SELECT min(COALESCE(r.hourly_rate_single, r.hourly_rate_multi, r.hourly_rate))
            FROM public.rooms AS r
            WHERE r.lounge_id = l.id
              AND r.is_active IS TRUE
              AND r.status <> 'deleted'
          ),
          0
        ),
        'promotions', CASE
          WHEN l.status = 'active' AND l.is_active IS TRUE THEN COALESCE(
            (
              SELECT jsonb_agg(to_jsonb(pr) ORDER BY pr.created_at DESC)
              FROM public.promotions AS pr
              WHERE pr.lounge_id = l.id
                AND pr.is_active IS TRUE
                AND (pr.expires_at IS NULL OR pr.expires_at > now())
            ),
            '[]'::jsonb
          )
          ELSE '[]'::jsonb
        END,
        'followed_at', f.created_at,
        'preferences', jsonb_build_object(
          'notify_enabled', COALESCE(p.notify_enabled, true),
          'lounge_open', COALESCE(p.notify_lounge_open, true),
          'good_slot', COALESCE(p.notify_good_slot, true),
          'offer', COALESCE(p.notify_offer, true),
          'tournament', COALESCE(p.notify_tournament, true),
          'room_type_free', COALESCE(p.notify_room_type, true),
          'is_default', p.user_id IS NULL
        )
      ) AS item
    FROM public.favorites AS f
    JOIN public.lounges AS l ON l.id = f.lounge_id
    LEFT JOIN public.lounge_follow_preferences AS p
      ON p.user_id = f.user_id
     AND p.lounge_id = f.lounge_id
    WHERE f.user_id = v_uid
    ORDER BY f.created_at DESC NULLS LAST, f.id DESC
    LIMIT v_limit
    OFFSET v_offset
  ) AS page;

  RETURN jsonb_build_object(
    'items', v_items,
    'total_count', v_total,
    'limit', v_limit,
    'offset', v_offset
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_wishlist(integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_wishlist(integer, integer)
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- W-04(b): read one follow's preferences
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_my_follow_preferences(p_lounge_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_row public.lounge_follow_preferences%ROWTYPE;
  v_following boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'LOUNGE_REQUIRED' USING ERRCODE = '22023';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.favorites AS f
    WHERE f.user_id = v_uid
      AND f.lounge_id = p_lounge_id
  ) INTO v_following;

  SELECT * INTO v_row
  FROM public.lounge_follow_preferences AS p
  WHERE p.user_id = v_uid
    AND p.lounge_id = p_lounge_id;

  RETURN jsonb_build_object(
    'lounge_id', p_lounge_id,
    'following', v_following,
    'notify_enabled', COALESCE(v_row.notify_enabled, true),
    'lounge_open', COALESCE(v_row.notify_lounge_open, true),
    'good_slot', COALESCE(v_row.notify_good_slot, true),
    'offer', COALESCE(v_row.notify_offer, true),
    'tournament', COALESCE(v_row.notify_tournament, true),
    'room_type_free', COALESCE(v_row.notify_room_type, true),
    'is_default', v_row.user_id IS NULL
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_follow_preferences(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_follow_preferences(uuid)
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- W-04(c): write a follow's preferences (audited)
-- ---------------------------------------------------------------------------
-- Upserts the whole row and appends one ledger line describing the change. The
-- ledger line is what makes "they muted offers in March" answerable later.
CREATE OR REPLACE FUNCTION public.set_my_follow_preferences(
  p_lounge_id uuid,
  p_notify_enabled boolean,
  p_notify_lounge_open boolean,
  p_notify_good_slot boolean,
  p_notify_offer boolean,
  p_notify_tournament boolean,
  p_notify_room_type boolean
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'LOUNGE_REQUIRED' USING ERRCODE = '22023';
  END IF;

  -- Preferences only exist for a lounge the user actually follows. Setting them on
  -- a non-followed lounge is a client bug, not a silent no-op.
  IF NOT EXISTS (
    SELECT 1
    FROM public.favorites AS f
    WHERE f.user_id = v_uid
      AND f.lounge_id = p_lounge_id
  ) THEN
    RAISE EXCEPTION 'NOT_FOLLOWING_LOUNGE' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.lounge_follow_preferences (
    user_id,
    lounge_id,
    notify_enabled,
    notify_lounge_open,
    notify_good_slot,
    notify_offer,
    notify_tournament,
    notify_room_type
  )
  VALUES (
    v_uid,
    p_lounge_id,
    COALESCE(p_notify_enabled, true),
    COALESCE(p_notify_lounge_open, true),
    COALESCE(p_notify_good_slot, true),
    COALESCE(p_notify_offer, true),
    COALESCE(p_notify_tournament, true),
    COALESCE(p_notify_room_type, true)
  )
  ON CONFLICT (user_id, lounge_id) DO UPDATE SET
    notify_enabled = EXCLUDED.notify_enabled,
    notify_lounge_open = EXCLUDED.notify_lounge_open,
    notify_good_slot = EXCLUDED.notify_good_slot,
    notify_offer = EXCLUDED.notify_offer,
    notify_tournament = EXCLUDED.notify_tournament,
    notify_room_type = EXCLUDED.notify_room_type;

  INSERT INTO public.wishlist_notification_events (
    user_id,
    lounge_id,
    event_kind,
    outcome,
    dedupe_key,
    metadata
  )
  VALUES (
    v_uid,
    p_lounge_id,
    'mute',
    'muted',
    'mute:' || p_lounge_id::text || ':' || v_uid::text || ':'
      || extract(epoch FROM now())::bigint::text,
    jsonb_build_object(
      'notify_enabled', COALESCE(p_notify_enabled, true),
      'lounge_open', COALESCE(p_notify_lounge_open, true),
      'good_slot', COALESCE(p_notify_good_slot, true),
      'offer', COALESCE(p_notify_offer, true),
      'tournament', COALESCE(p_notify_tournament, true),
      'room_type_free', COALESCE(p_notify_room_type, true)
    )
  );

  RETURN public.get_my_follow_preferences(p_lounge_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.set_my_follow_preferences(
  uuid, boolean, boolean, boolean, boolean, boolean, boolean
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_my_follow_preferences(
  uuid, boolean, boolean, boolean, boolean, boolean, boolean
) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- W-04(d): toggle one type on one follow
-- ---------------------------------------------------------------------------
-- The per-lounge settings screen flips one switch at a time; sending the whole row
-- from the client would risk a stale value overwriting a concurrent change.
CREATE OR REPLACE FUNCTION public.set_my_follow_type(
  p_lounge_id uuid,
  p_kind text,
  p_enabled boolean
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_kind text := lower(btrim(COALESCE(p_kind, '')));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF v_kind NOT IN (
    'lounge_open', 'good_slot', 'offer', 'tournament', 'room_type_free'
  ) THEN
    RAISE EXCEPTION 'INVALID_NOTIFICATION_KIND: %', COALESCE(p_kind, '<null>')
      USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.favorites AS f
    WHERE f.user_id = v_uid
      AND f.lounge_id = p_lounge_id
  ) THEN
    RAISE EXCEPTION 'NOT_FOLLOWING_LOUNGE' USING ERRCODE = '42501';
  END IF;

  -- Create the row with defaults first, so a first-ever toggle starts from "on"
  -- rather than from an arbitrary partial state.
  INSERT INTO public.lounge_follow_preferences (user_id, lounge_id)
  VALUES (v_uid, p_lounge_id)
  ON CONFLICT (user_id, lounge_id) DO NOTHING;

  UPDATE public.lounge_follow_preferences AS p
  SET notify_lounge_open = CASE WHEN v_kind = 'lounge_open'
                                THEN COALESCE(p_enabled, true)
                                ELSE p.notify_lounge_open END,
      notify_good_slot = CASE WHEN v_kind = 'good_slot'
                              THEN COALESCE(p_enabled, true)
                              ELSE p.notify_good_slot END,
      notify_offer = CASE WHEN v_kind = 'offer'
                          THEN COALESCE(p_enabled, true)
                          ELSE p.notify_offer END,
      notify_tournament = CASE WHEN v_kind = 'tournament'
                               THEN COALESCE(p_enabled, true)
                               ELSE p.notify_tournament END,
      notify_room_type = CASE WHEN v_kind = 'room_type_free'
                              THEN COALESCE(p_enabled, true)
                              ELSE p.notify_room_type END
  WHERE p.user_id = v_uid
    AND p.lounge_id = p_lounge_id;

  INSERT INTO public.wishlist_notification_events (
    user_id,
    lounge_id,
    event_kind,
    outcome,
    dedupe_key,
    metadata
  )
  VALUES (
    v_uid,
    p_lounge_id,
    'mute',
    'muted',
    'mute:' || p_lounge_id::text || ':' || v_uid::text || ':'
      || extract(epoch FROM now())::bigint::text,
    jsonb_build_object('kind', v_kind, 'enabled', COALESCE(p_enabled, true))
  );

  RETURN public.get_my_follow_preferences(p_lounge_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.set_my_follow_type(uuid, text, boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_my_follow_type(uuid, text, boolean)
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- W-04(e): one-tap mute from the notification itself
-- ---------------------------------------------------------------------------
-- "Reachable in one tap from the notification itself." This is the whole-lounge
-- switch, not an unfollow: the lounge stays in the wishlist (decision D6).
CREATE OR REPLACE FUNCTION public.mute_my_lounge_notifications(p_lounge_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.favorites AS f
    WHERE f.user_id = v_uid
      AND f.lounge_id = p_lounge_id
  ) THEN
    RAISE EXCEPTION 'NOT_FOLLOWING_LOUNGE' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.lounge_follow_preferences (user_id, lounge_id, notify_enabled)
  VALUES (v_uid, p_lounge_id, false)
  ON CONFLICT (user_id, lounge_id) DO UPDATE SET
    notify_enabled = false;

  INSERT INTO public.wishlist_notification_events (
    user_id,
    lounge_id,
    event_kind,
    outcome,
    dedupe_key,
    metadata
  )
  VALUES (
    v_uid,
    p_lounge_id,
    'mute',
    'muted',
    'mute:' || p_lounge_id::text || ':' || v_uid::text || ':'
      || extract(epoch FROM now())::bigint::text,
    jsonb_build_object('scope', 'lounge', 'notify_enabled', false)
  );

  RETURN jsonb_build_object(
    'lounge_id', p_lounge_id,
    'notify_enabled', false,
    'still_following', true
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.mute_my_lounge_notifications(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mute_my_lounge_notifications(uuid)
  TO authenticated, service_role;

COMMIT;
