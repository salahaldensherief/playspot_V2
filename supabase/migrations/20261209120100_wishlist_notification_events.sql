-- Wishlist follow (W-02): the notification event ledger and booking attribution.
--
-- Why a ledger and not just rows in public.notifications:
--   1. The existing dedupe guards are per-entity, inside a 5 minute window
--      (guard_duplicate_booking_notification, guard_duplicate_event_notification).
--      They cannot express "this user has had three from this lounge this week",
--      which is the actual risk in this feature.
--   2. A suppression is information too. Recording WHY something was not sent is
--      what makes the frequency rules auditable instead of mysterious.
--   3. Attribution needs a stable link from a booking back to the notification that
--      plausibly caused it. public.notifications has no such link and I am not
--      adding a column to it.
--
-- Additive only.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

CREATE SCHEMA IF NOT EXISTS private;

-- ---------------------------------------------------------------------------
-- W-02(a): wishlist notification events
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.wishlist_notification_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  lounge_id uuid NOT NULL,
  -- The domain event that fired. 'handover' and 'mute' are not user-facing kinds;
  -- they are the markers written when a lounge changes hands (D7) and when a user
  -- switches a type off (D6), so both stay visible in hindsight.
  event_kind text NOT NULL,
  -- What happened to it.
  outcome text NOT NULL,
  -- Stable identity of "this specific thing happened". One send per key, ever.
  dedupe_key text NOT NULL,
  notification_id uuid
    REFERENCES public.notifications (id) ON DELETE SET NULL,
  priority_rank smallint NOT NULL DEFAULT 0,
  slot_start_at timestamp with time zone,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT wishlist_notification_events_kind_check CHECK (
    event_kind = ANY (ARRAY[
      'lounge_open',
      'good_slot',
      'offer',
      'tournament',
      'room_type_free',
      'handover',
      'mute'
    ]::text[])
  ),
  CONSTRAINT wishlist_notification_events_outcome_check CHECK (
    outcome = ANY (ARRAY[
      'sent',
      'suppressed_frequency',
      'suppressed_preference',
      'suppressed_priority',
      'suppressed_quiet_hours',
      'suppressed_duplicate',
      'suppressed_handover',
      'muted'
    ]::text[])
  ),
  CONSTRAINT wishlist_notification_events_sent_has_notification CHECK (
    outcome <> 'sent' OR notification_id IS NOT NULL
  )
);

COMMENT ON TABLE public.wishlist_notification_events IS
  'Append-only ledger of wishlist notification dispatches and suppressions. One row per attempt, with the reason.';

-- Frequency reads: "how many has this user had since X", "when was the last one
-- from this lounge".
CREATE INDEX IF NOT EXISTS idx_wishlist_events_user_created
  ON public.wishlist_notification_events (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_wishlist_events_lounge_user_created
  ON public.wishlist_notification_events (lounge_id, user_id, created_at DESC);

-- Attribution lookup at booking insert time.
CREATE INDEX IF NOT EXISTS idx_wishlist_events_user_lounge_sent
  ON public.wishlist_notification_events (user_id, lounge_id, created_at DESC)
  WHERE outcome = 'sent';

-- One send per dedupe key, enforced by the database rather than by the caller.
-- Suppressions are deliberately NOT covered: the same key may be attempted again
-- after a frequency window has passed, and each attempt should be recorded.
CREATE UNIQUE INDEX IF NOT EXISTS uq_wishlist_events_sent_dedupe_key
  ON public.wishlist_notification_events (dedupe_key)
  WHERE outcome = 'sent';

-- RLS: the user may read the history of their own notifications (it explains the
-- feature to them and to support). Nothing may write through the client API: rows
-- are produced only by SECURITY DEFINER functions in this feature.
ALTER TABLE public.wishlist_notification_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own wishlist events"
  ON public.wishlist_notification_events;
CREATE POLICY "Users can view own wishlist events"
  ON public.wishlist_notification_events
  FOR SELECT
  USING (user_id = (SELECT auth.uid()));

-- No INSERT / UPDATE / DELETE policy exists on purpose. With RLS enabled and no
-- permissive policy for those commands, every client write is denied.

-- ---------------------------------------------------------------------------
-- W-02(b): booking attribution
-- ---------------------------------------------------------------------------
-- One row per booking that can be traced back to a wishlist notification.
-- This is the measurement the feature is judged on, so it gets its own table and
-- its own append-only shape rather than a column on public.bookings.
CREATE TABLE IF NOT EXISTS public.wishlist_booking_attributions (
  booking_id uuid PRIMARY KEY
    REFERENCES public.bookings (id) ON DELETE CASCADE,
  notification_id uuid
    REFERENCES public.notifications (id) ON DELETE SET NULL,
  event_id uuid
    REFERENCES public.wishlist_notification_events (id) ON DELETE SET NULL,
  user_id uuid NOT NULL,
  lounge_id uuid NOT NULL,
  event_kind text NOT NULL,
  -- Wall-clock distance between the notification and the booking, for judging how
  -- long the nudge actually lives.
  hours_since_notification numeric(10, 2) NOT NULL,
  attributed_at timestamp with time zone NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.wishlist_booking_attributions IS
  'Bookings that followed a wishlist notification for the same user and lounge within the attribution window. Last-touch, windowed.';

CREATE INDEX IF NOT EXISTS idx_wishlist_attributions_user_created
  ON public.wishlist_booking_attributions (user_id, attributed_at DESC);

CREATE INDEX IF NOT EXISTS idx_wishlist_attributions_lounge_created
  ON public.wishlist_booking_attributions (lounge_id, attributed_at DESC);

CREATE INDEX IF NOT EXISTS idx_wishlist_attributions_kind
  ON public.wishlist_booking_attributions (event_kind, attributed_at DESC);

-- RLS: enabled with no policies at all. No client may read or write this table;
-- it is read by the service role and by the analytics contract only. Attribution
-- carries revenue-adjacent information and is not user-facing.
ALTER TABLE public.wishlist_booking_attributions ENABLE ROW LEVEL SECURITY;

COMMIT;
