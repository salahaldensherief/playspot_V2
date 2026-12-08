-- A-07: Harden profile bootstrap trigger and default role.
-- 1. Change public.profiles.role default from 'cashier' to 'user' so any insert
--    that omits role never creates a privileged staff account.
-- 2. Harden public.handle_new_user() with SET search_path TO '' and remove the
--    broad EXCEPTION WHEN OTHERS swallow so a failed profile bootstrap fails
--    loudly instead of leaving an orphaned auth.users row with no profile.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

ALTER TABLE public.profiles
  ALTER COLUMN role SET DEFAULT 'user'::text;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  INSERT INTO public.profiles (
    id,
    full_name,
    email,
    avatar_url,
    role,
    is_active,
    is_setup_completed,
    is_banned,
    points
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'avatar_url', NEW.raw_user_meta_data->>'picture', ''),
    'user',
    true,
    false,
    false,
    0
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    full_name = CASE
      WHEN public.profiles.full_name IS NULL OR public.profiles.full_name = ''
      THEN EXCLUDED.full_name
      ELSE public.profiles.full_name
    END,
    avatar_url = CASE
      WHEN public.profiles.avatar_url IS NULL OR public.profiles.avatar_url = ''
      THEN EXCLUDED.avatar_url
      ELSE public.profiles.avatar_url
    END;

  RETURN NEW;
END;
$function$;

-- Wrap sibling signup triggers in their own exception blocks so a failure in
-- signup bonus or notification settings cannot block auth.users / profiles signup
-- now that handle_new_user no longer swallows errors.
CREATE OR REPLACE FUNCTION public.award_signup_bonus()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  BEGIN
    INSERT INTO public.points_transactions (
      user_id,
      points,
      type,
      reference_id,
      description
    )
    SELECT
      NEW.id,
      100,
      'earn_signup_bonus',
      NEW.id,
      'هدية التسجيل'
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.points_transactions
      WHERE user_id = NEW.id
        AND type = 'earn_signup_bonus'
    );

    IF FOUND THEN
      UPDATE public.profiles
      SET points = COALESCE(points, 0) + 100,
          updated_at = now()
      WHERE id = NEW.id;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'award_signup_bonus error for user %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user_notification_settings()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  BEGIN
    INSERT INTO public.notification_settings (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'handle_new_user_notification_settings error for user %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$function$;

COMMIT;
