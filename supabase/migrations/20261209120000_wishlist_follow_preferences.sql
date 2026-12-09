-- Wishlist follow (W-01): follow timestamp + per-lounge notification preferences.
--
-- D1: a follow IS a public.favorites row. No second wishlist table, no second heart.
--     favorites already carries UNIQUE (user_id, lounge_id), a cascade to lounges,
--     user-scoped RLS and an existing heart widget that writes to it.
--
-- W-01(a): favorites.created_at so frequency rules and "new follow" have a start time.
--          Nullable with a stable default -> Postgres takes the fast ALTER path, no
--          table rewrite, no backfill statement, existing rows read as "followed
--          before this feature".
--
-- W-01(b): per-lounge preferences. NO ROW MEANS "followed, every type on", which is
--          the required default (D5). A row is only written when the user changes
--          something, so following costs one insert into favorites and nothing else.
--
-- Additive only. Nothing is dropped or renamed.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- The private schema is where this repository keeps internal helpers and tables.
CREATE SCHEMA IF NOT EXISTS private;

-- W-01(a) -------------------------------------------------------------------
ALTER TABLE public.favorites
  ADD COLUMN IF NOT EXISTS created_at timestamp with time zone DEFAULT now();

-- W-01(b) -------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.lounge_follow_preferences (
  user_id uuid NOT NULL
    REFERENCES auth.users (id) ON DELETE CASCADE,
  lounge_id uuid NOT NULL
    REFERENCES public.lounges (id) ON DELETE CASCADE,
  -- Master switch for this lounge. "Turn this lounge off" is one tap and one flag;
  -- it is deliberately separate from unfollowing, which is the favorites row.
  notify_enabled boolean NOT NULL DEFAULT true,
  notify_lounge_open boolean NOT NULL DEFAULT true,
  notify_good_slot boolean NOT NULL DEFAULT true,
  notify_offer boolean NOT NULL DEFAULT true,
  notify_tournament boolean NOT NULL DEFAULT true,
  notify_room_type boolean NOT NULL DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT lounge_follow_preferences_pkey PRIMARY KEY (user_id, lounge_id)
);

COMMENT ON TABLE public.lounge_follow_preferences IS
  'Per-lounge notification preferences for a followed lounge. Absence of a row means followed with every type enabled (default-on).';
COMMENT ON COLUMN public.lounge_follow_preferences.notify_enabled IS
  'Master switch for notifications from this lounge. Does not unfollow: the favorites row is untouched.';

-- The primary key already serves (user_id, lounge_id) lookups, which is the only
-- access pattern producers and the read RPC use. No second index is added.

CREATE OR REPLACE FUNCTION private.touch_lounge_follow_preferences()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_touch_lounge_follow_preferences
  ON public.lounge_follow_preferences;
CREATE TRIGGER trg_touch_lounge_follow_preferences
  BEFORE UPDATE ON public.lounge_follow_preferences
  FOR EACH ROW
  EXECUTE FUNCTION private.touch_lounge_follow_preferences();

-- RLS: same shape as notification_settings and user_devices.
-- Ownership predicate uses (SELECT auth.uid()) so it is evaluated once per query,
-- not once per row -- the convention used throughout this schema.
--
-- SELECT only, on purpose. Every write goes through the audited RPCs in
-- 20261209120300_wishlist_read_write_contract.sql, which upsert the row and append
-- the change to wishlist_notification_events. One write path, one audit trail.
-- A client that writes this table directly gets a permission error, not a silent
-- un-audited change.
ALTER TABLE public.lounge_follow_preferences ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own follow preferences"
  ON public.lounge_follow_preferences;
CREATE POLICY "Users can view own follow preferences"
  ON public.lounge_follow_preferences
  FOR SELECT
  USING (user_id = (SELECT auth.uid()));

-- No INSERT / UPDATE / DELETE policy exists on purpose. With RLS enabled and no
-- permissive policy for those commands, every client write is denied.

COMMIT;
