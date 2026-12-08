-- Block 4 (N-01, N-02, N-04, N-07, N-08, N-09, N-11, N-13, N-17):
-- - N-01: Helper is_allowed_notification_type() + notifications_type_check including staff_alert & shift_pending_approval
-- - N-02: Commit real handle_notification_webhook() (Vault secret + pg_net), guarded against local/test egress
-- - N-04: Add profiles.language ('ar'|'en') + set_my_language() RPC
-- - N-07: Add get_unread_notification_count() RPC
-- - N-08 / N-11: Add user_devices table + RLS + backfill + register_my_device_token() + clear_my_fcm_token()
-- - N-09: Add push_attempted_at, push_status, push_error delivery audit columns on notifications
-- - N-13: Idempotently add public.notifications to supabase_realtime publication
-- - N-17: Add notification_settings.staff_alerts column and re-type legacy staff alert rows

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- N-01 / N-21: Canonical allowed notification types validator
CREATE OR REPLACE FUNCTION public.is_allowed_notification_type(p_type text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT p_type = ANY (ARRAY[
    -- 26 live values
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
    -- 6 values missing on live (N-01)
    'booking_confirmed',
    'booking_rejected',
    'booking_reminder',
    'booking_completed',
    'staff_action_required',
    'general',
    -- Additional SQL producer & foundation migration values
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
    -- N-17 / N-18 dedicated staff alert & shift approval types
    'staff_alert',
    'shift_pending_approval'
  ]::text[]);
$function$;

REVOKE ALL ON FUNCTION public.is_allowed_notification_type(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_allowed_notification_type(text) TO authenticated, service_role;

ALTER TABLE public.notifications
  DROP CONSTRAINT IF EXISTS notifications_type_check;

ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_type_check
  CHECK (public.is_allowed_notification_type(type))
  NOT VALID;

ALTER TABLE public.notifications
  VALIDATE CONSTRAINT notifications_type_check;

-- N-02: Real push transport webhook (Vault secret + pg_net), guarded so local/test stacks never fail or egress
CREATE OR REPLACE FUNCTION public.handle_notification_webhook()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE
  v_secret_key text;
  v_url text := 'https://tgpdexoitemmpruepgyt.supabase.co/functions/v1/send-fcm-notification';
  v_has_http_post boolean := false;
BEGIN
  -- Local / fixture safety guard: skip external egress when local dev marker is set
  IF COALESCE(current_setting('playspot.local_dev_marker', true), '') = '1' THEN
    RETURN NEW;
  END IF;

  -- Skip cleanly on minimal/isolated databases without Vault or pg_net
  IF to_regclass('vault.decrypted_secrets') IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'net'
      AND p.proname = 'http_post'
  ) INTO v_has_http_post;

  IF NOT v_has_http_post THEN
    RETURN NEW;
  END IF;

  SELECT decrypted_secret INTO v_secret_key
  FROM vault.decrypted_secrets
  WHERE name = 'edge_function_key'
  LIMIT 1;

  IF v_secret_key IS NULL OR btrim(v_secret_key) = '' THEN
    RETURN NEW;
  END IF;

  PERFORM net.http_post(
    url := v_url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', v_secret_key
    ),
    body := jsonb_build_object(
      'record', row_to_json(NEW),
      'type', TG_OP,
      'table', TG_TABLE_NAME,
      'schema', TG_TABLE_SCHEMA
    )
  );

  RETURN NEW;
END;
$function$;

-- Security: ensure internal_get_edge_function_key() cannot be executed by PUBLIC, anon, or authenticated
DO $revoke_edge_key$
BEGIN
  IF to_regprocedure('public.internal_get_edge_function_key()') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.internal_get_edge_function_key() FROM PUBLIC, anon, authenticated;
    GRANT EXECUTE ON FUNCTION public.internal_get_edge_function_key() TO service_role;
  END IF;
END;
$revoke_edge_key$;

-- N-04: Persist user preferred push language on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS language text NOT NULL DEFAULT 'ar';

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_language_check;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_language_check
  CHECK (language IN ('ar', 'en'));

CREATE OR REPLACE FUNCTION public.set_my_language(p_language text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_lang text := lower(btrim(COALESCE(p_language, '')));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF v_lang LIKE 'en%' THEN
    v_lang := 'en';
  ELSIF v_lang LIKE 'ar%' THEN
    v_lang := 'ar';
  ELSE
    RAISE EXCEPTION 'UNSUPPORTED_LANGUAGE' USING ERRCODE = '22023';
  END IF;

  UPDATE public.profiles
  SET language = v_lang,
      updated_at = now()
  WHERE id = v_uid;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_my_language(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_my_language(text) TO authenticated, service_role;

-- N-07: Server-side unread notification count RPC
CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
 RETURNS integer
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RETURN 0;
  END IF;

  SELECT count(*)::integer
  INTO v_count
  FROM public.notifications AS n
  WHERE n.user_id = v_uid
    AND COALESCE(n.is_read, false) IS FALSE;

  RETURN COALESCE(v_count, 0);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_unread_notification_count() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_unread_notification_count() TO authenticated, service_role;

-- N-08 & N-11: Multi-device FCM token registry and clean sign-out token removal
CREATE TABLE IF NOT EXISTS public.user_devices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  token text NOT NULL,
  platform text NOT NULL DEFAULT 'unknown',
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_devices_user_token_unique UNIQUE (user_id, token)
);

CREATE INDEX IF NOT EXISTS idx_user_devices_user_id
  ON public.user_devices (user_id);

CREATE INDEX IF NOT EXISTS idx_user_devices_token
  ON public.user_devices (token);

ALTER TABLE public.user_devices ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own devices" ON public.user_devices;
CREATE POLICY "Users can view own devices"
  ON public.user_devices
  FOR SELECT
  USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users can insert own devices" ON public.user_devices;
CREATE POLICY "Users can insert own devices"
  ON public.user_devices
  FOR INSERT
  WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users can update own devices" ON public.user_devices;
CREATE POLICY "Users can update own devices"
  ON public.user_devices
  FOR UPDATE
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users can delete own devices" ON public.user_devices;
CREATE POLICY "Users can delete own devices"
  ON public.user_devices
  FOR DELETE
  USING (user_id = (SELECT auth.uid()));

-- Backfill existing profiles.fcm_token into user_devices
INSERT INTO public.user_devices (user_id, token, platform, last_seen_at)
SELECT p.id, p.fcm_token, 'unknown', now()
FROM public.profiles AS p
WHERE p.fcm_token IS NOT NULL
  AND btrim(p.fcm_token) <> ''
ON CONFLICT (user_id, token) DO NOTHING;

CREATE OR REPLACE FUNCTION public.register_my_device_token(
  p_token text,
  p_platform text DEFAULT 'unknown'
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_token text := btrim(COALESCE(p_token, ''));
  v_platform text := lower(btrim(COALESCE(NULLIF(p_platform, ''), 'unknown')));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF v_token = '' THEN
    RAISE EXCEPTION 'INVALID_FCM_TOKEN' USING ERRCODE = '22023';
  END IF;

  -- If this physical device token previously belonged to another user, detach it
  DELETE FROM public.user_devices
  WHERE token = v_token
    AND user_id IS DISTINCT FROM v_uid;

  INSERT INTO public.user_devices (user_id, token, platform, last_seen_at)
  VALUES (v_uid, v_token, v_platform, now())
  ON CONFLICT (user_id, token)
  DO UPDATE SET
    platform = EXCLUDED.platform,
    last_seen_at = now();

  -- Keep legacy profiles.fcm_token populated for backward compatibility
  UPDATE public.profiles
  SET fcm_token = v_token,
      updated_at = now()
  WHERE id = v_uid;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_my_device_token(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_my_device_token(text, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.clear_my_fcm_token(
  p_token text DEFAULT NULL::text
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_token text := NULLIF(btrim(COALESCE(p_token, '')), '');
  v_fallback_token text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF v_token IS NOT NULL THEN
    DELETE FROM public.user_devices
    WHERE user_id = v_uid
      AND token = v_token;
  ELSE
    DELETE FROM public.user_devices
    WHERE user_id = v_uid;
  END IF;

  SELECT ud.token
  INTO v_fallback_token
  FROM public.user_devices AS ud
  WHERE ud.user_id = v_uid
  ORDER BY ud.last_seen_at DESC
  LIMIT 1;

  UPDATE public.profiles
  SET fcm_token = v_fallback_token,
      updated_at = now()
  WHERE id = v_uid;
END;
$function$;

REVOKE ALL ON FUNCTION public.clear_my_fcm_token(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.clear_my_fcm_token(text) TO authenticated, service_role;

-- N-09: Push delivery observability columns on notifications
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS push_attempted_at timestamptz,
  ADD COLUMN IF NOT EXISTS push_status text,
  ADD COLUMN IF NOT EXISTS push_error text;

ALTER TABLE public.notifications
  DROP CONSTRAINT IF EXISTS notifications_push_status_check;

ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_push_status_check
  CHECK (push_status IS NULL OR push_status IN ('sent', 'partial', 'failed', 'skipped'));

-- N-13: Ensure public.notifications is in supabase_realtime publication
DO $realtime$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime'
  ) AND NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
END;
$realtime$;

-- N-17: Separate staff_alerts preference switch and re-type legacy staff alert rows
ALTER TABLE public.notification_settings
  ADD COLUMN IF NOT EXISTS staff_alerts boolean NOT NULL DEFAULT true;

UPDATE public.notifications
SET type = 'staff_alert'
WHERE type = 'booking'
  AND (
    metadata->>'request_type' = 'booking_extension'
    OR metadata->>'action' = 'contact_customer_for_confirmation'
    OR metadata->>'alert_kind' = 'extension_requested'
  );

COMMIT;
