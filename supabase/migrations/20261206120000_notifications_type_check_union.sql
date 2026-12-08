-- N-01: Unify notifications_type_check across every live, foundation, and SQL producer type.
-- Live hosted DB (ref tgpdexoitemmpruepgyt) had the narrow 26-value check, missing
-- booking_confirmed, booking_rejected, booking_reminder, booking_completed,
-- staff_action_required, general, price_change, info, and foundation types.

BEGIN;

ALTER TABLE public.notifications
  DROP CONSTRAINT IF EXISTS notifications_type_check;

ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_type_check
  CHECK (type = ANY (ARRAY[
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
    'growth_insight'
  ]::text[]))
  NOT VALID;

ALTER TABLE public.notifications
  VALIDATE CONSTRAINT notifications_type_check;

COMMIT;
