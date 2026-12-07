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

COMMIT;
