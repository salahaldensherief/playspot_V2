BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

-- The audited writer already upserts (user, lounge, key). Retain that unique
-- constraint and every existing row; remove only the contradictory older key.
DO $guard$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
    WHERE conrelid='public.staff_permissions'::regclass
      AND conname='unique_staff_user_permission' AND contype='u'
      AND pg_get_constraintdef(oid)='UNIQUE (user_id, lounge_id, permission_key)')
    OR NOT EXISTS (SELECT 1 FROM pg_constraint
    WHERE conrelid='public.staff_permissions'::regclass
      AND conname='staff_permissions_user_id_permission_key_key' AND contype='u'
      AND pg_get_constraintdef(oid)='UNIQUE (user_id, permission_key)') THEN
    RAISE EXCEPTION 'STAFF_PERMISSION_UNIQUENESS_PREIMAGE_MISMATCH';
  END IF;
END $guard$;
ALTER TABLE public.staff_permissions
  DROP CONSTRAINT staff_permissions_user_id_permission_key_key;

-- A valid JWT must not retain branch permissions after an Auth account ban or
-- deletion. Memberships have no enabled flag: removing the scoped membership
-- revokes a secondary branch; the existing primary-profile role is unchanged.
DO $patch$
DECLARE s text; old text := 'WHERE p.id=p_user_id AND p.is_active IS TRUE AND p.is_banned IS FALSE';
BEGIN
  s:=pg_get_functiondef('private.permission_role(uuid,uuid)'::regprocedure);
  IF (length(s)-length(replace(s,old,'')))/length(old)<>1 THEN
    RAISE EXCEPTION 'BRANCH_PERMISSION_ROLE_PREIMAGE_MISMATCH';
  END IF;
  EXECUTE replace(s,old,old || E'\n    AND u.deleted_at IS NULL AND (u.banned_until IS NULL OR u.banned_until<=now())');
END $patch$;
COMMIT;
