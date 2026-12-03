-- Forward-only authorization repair. Preserve the effective read projection,
-- function identity and owner across the two known live-read revisions.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $migration$
DECLARE
  v_function regprocedure := to_regprocedure('public.get_live_bookings_with_items(uuid)');
  v_definition text;
  v_entry text := E'BEGIN\n  IF p_lounge_id IS NULL THEN';
  v_initial_guarded_entry text := E'BEGIN\n  -- live_bookings_active_actor_guard_v1\n  PERFORM private.require_active_booking_actor();\n\n  IF p_lounge_id IS NULL THEN';
  v_guarded_entry text := $entry$BEGIN
  -- live_bookings_active_actor_guard_v1
  PERFORM private.require_active_booking_actor();
  -- Retained JWTs must not outlive an Auth ban or soft deletion.
  IF EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id = auth.uid()
      AND (u.banned_until > now() OR u.deleted_at IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'Active Auth account required' USING ERRCODE = '42501';
  END IF;

  IF p_lounge_id IS NULL THEN$entry$;
  v_old_scope text := $scope$  IF NOT (
    public.is_super_admin()
    OR EXISTS (
      SELECT 1 FROM public.lounges l
      WHERE l.id = p_lounge_id AND l.owner_id = auth.uid()
    )
    OR public.has_lounge_permission(p_lounge_id, 'bookings.view')
    OR public.has_lounge_permission(p_lounge_id, 'sessions_control')
  ) THEN$scope$;
  v_new_scope text := $scope$  IF (
    private.can_operate_playspot_lounge(p_lounge_id) IS TRUE
    AND (
      public.is_super_admin() IS TRUE
      OR EXISTS (
        SELECT 1 FROM public.lounges l
        WHERE l.id = p_lounge_id AND l.owner_id = auth.uid()
      )
      OR public.has_lounge_permission(p_lounge_id, 'bookings.view') IS TRUE
      OR public.has_lounge_permission(p_lounge_id, 'sessions_control') IS TRUE
    )
  ) IS NOT TRUE THEN$scope$;
BEGIN
  IF v_function IS NULL
     OR to_regprocedure('private.require_active_booking_actor()') IS NULL
     OR to_regprocedure('private.can_operate_playspot_lounge(uuid)') IS NULL THEN
    RAISE EXCEPTION 'LIVE_READ_AUTHORIZATION_PREREQUISITES_MISSING' USING ERRCODE = '55000';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p
    WHERE p.oid = v_function AND p.prosecdef IS TRUE
      AND p.prorettype = 'jsonb'::regtype
      AND p.proargnames = ARRAY['p_lounge_id']::text[]
      AND p.proconfig @> ARRAY['search_path=""']::text[]
  ) THEN
    RAISE EXCEPTION 'UNSUPPORTED_LIVE_READ_SECURITY_CONTEXT' USING ERRCODE = '55000';
  END IF;
  SELECT replace(pg_catalog.pg_get_functiondef(v_function), chr(13), '') INTO v_definition;
  IF position('-- live_bookings_active_actor_guard_v1' IN v_definition) > 0 THEN
    -- Only the explicitly tested, uncommitted local draft preimage is accepted
    -- during isolated development; no historical migration is edited or replayed.
    IF position(v_initial_guarded_entry IN v_definition) > 0
       AND position(v_new_scope IN v_definition) > 0 THEN
      EXECUTE replace(v_definition, v_initial_guarded_entry, v_guarded_entry);
      RETURN;
    END IF;
    IF position(v_guarded_entry IN v_definition) = 0
       OR position(v_new_scope IN v_definition) = 0 THEN
      RAISE EXCEPTION 'INCOMPATIBLE_LIVE_READ_AUTHORIZATION_GUARD' USING ERRCODE = '55000';
    END IF;
    RETURN;
  END IF;
  -- Unknown preimages stop rather than dropping/recreating an overload or
  -- replacing an unrelated function body. Never alter query/response semantics.
  IF (length(v_definition) - length(replace(v_definition, v_entry, ''))) / length(v_entry) <> 1
     OR (length(v_definition) - length(replace(v_definition, v_old_scope, ''))) / length(v_old_scope) <> 1 THEN
    RAISE EXCEPTION 'UNSUPPORTED_LIVE_READ_AUTHORIZATION_PREIMAGE' USING ERRCODE = '55000';
  END IF;
  EXECUTE replace(replace(v_definition, v_entry, v_guarded_entry), v_old_scope, v_new_scope);
END;
$migration$;
-- Some preserved baselines retained default PUBLIC execution. Deny anonymous
-- entry explicitly, retaining the established authenticated/backend roles.
REVOKE EXECUTE ON FUNCTION public.get_live_bookings_with_items(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_live_bookings_with_items(uuid)
  TO authenticated, service_role, supabase_auth_admin;
COMMIT;
