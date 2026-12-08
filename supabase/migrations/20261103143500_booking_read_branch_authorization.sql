-- Forward-only read authorization. Query projections, function identities and
-- financial values are preserved. Unknown function preimages fail closed.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

CREATE OR REPLACE FUNCTION private.require_booking_read_access(
  p_lounge_id uuid, p_allow_global boolean DEFAULT false
) RETURNS void
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path = ''
AS $guard$
DECLARE v_actor uuid := private.require_active_booking_actor();
BEGIN
  IF EXISTS (SELECT 1 FROM auth.users u WHERE u.id=v_actor
    AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'Active Auth account required' USING ERRCODE='42501';
  END IF;
  IF p_lounge_id IS NULL AND p_allow_global
     AND public.is_super_admin() IS TRUE THEN RETURN; END IF;
  IF (private.can_operate_playspot_lounge(p_lounge_id) IS TRUE
      AND (public.is_super_admin() IS TRUE
        OR EXISTS (SELECT 1 FROM public.lounges l
                   WHERE l.id=p_lounge_id AND l.owner_id=v_actor)
        OR public.has_lounge_permission(p_lounge_id,'bookings.view') IS TRUE))
      IS NOT TRUE THEN
    RAISE EXCEPTION 'BOOKING_READ_PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
END;
$guard$;
REVOKE ALL ON FUNCTION private.require_booking_read_access(uuid,boolean)
  FROM PUBLIC, anon, authenticated;

DO $migration$
DECLARE
  v_function regprocedure;
  v_definition text;
  v_old_scope text := $old$  SELECT role, lounge_id INTO v_role, v_own_lounge
  FROM public.profiles
  WHERE id = auth.uid();

  IF v_role IS NULL OR (v_role <> 'super_admin' AND v_own_lounge IS NULL) THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;

  IF v_role = 'super_admin' THEN
    v_target_lounge := p_lounge_id;
  ELSE
    IF p_lounge_id IS NOT NULL AND p_lounge_id <> v_own_lounge THEN
      RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
    END IF;
    v_target_lounge := v_own_lounge;
  END IF;$old$;
  v_scope text := $new$  -- booking_read_branch_guard_v1
  SELECT lounge_id INTO v_own_lounge FROM public.profiles WHERE id=auth.uid();
  v_target_lounge := CASE WHEN public.is_super_admin() IS TRUE
    THEN p_lounge_id ELSE COALESCE(p_lounge_id,v_own_lounge) END;
  PERFORM private.require_booking_read_access(v_target_lounge,true);$new$;
  v_canonical_entry text := $entry$  PERFORM private.require_active_booking_actor();$entry$;
  v_canonical_guard text := $entry$  PERFORM private.require_active_booking_actor();
  -- booking_read_branch_guard_v1
  IF EXISTS (SELECT 1 FROM auth.users u WHERE u.id=auth.uid()
    AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'Active Auth account required' USING ERRCODE='42501';
  END IF;
  IF p_lounge_id IS NOT NULL THEN
    PERFORM private.require_booking_read_access(p_lounge_id,false);
  END IF;$entry$;
  v_page_entry text := '  PERFORM private.assert_lounge_operator(p_lounge_id, true);';
  v_page_guard text := $page$  -- booking_read_branch_guard_v1
  PERFORM private.require_booking_read_access(p_lounge_id,false);$page$;
BEGIN
  IF to_regprocedure('private.require_active_booking_actor()') IS NULL
    OR to_regprocedure('private.can_operate_playspot_lounge(uuid)') IS NULL THEN
    RAISE EXCEPTION 'BOOKING_READ_PREREQUISITES_MISSING' USING ERRCODE='55000';
  END IF;
  v_function:=to_regprocedure('public.get_all_bookings_admin(uuid,text,integer,integer,text,text,date)');
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid=v_function
    AND p.prosecdef AND p.prorettype='jsonb'::regtype
    AND p.proargnames=ARRAY['p_lounge_id','p_status','p_limit','p_offset',
                          'p_search','p_payment_status','p_date']::text[]) THEN
    RAISE EXCEPTION 'UNSUPPORTED_BOOKING_LIST_SIGNATURE' USING ERRCODE='55000';
  END IF;
  SELECT replace(pg_catalog.pg_get_functiondef(v_function),chr(13),'') INTO v_definition;
  IF position('booking_read_branch_guard_v1' IN v_definition)>0 THEN
    IF position(v_scope IN v_definition)=0 AND position(v_canonical_guard IN v_definition)=0 THEN
      RAISE EXCEPTION 'INCOMPATIBLE_BOOKING_LIST_GUARD' USING ERRCODE='55000';
    END IF;
  ELSIF (length(v_definition)-length(replace(v_definition,v_old_scope,'')))/length(v_old_scope)=1 THEN
    EXECUTE replace(v_definition,v_old_scope,v_scope);
  ELSIF position('v_lounge_ids uuid[]' IN v_definition)>0
    AND position('public.has_lounge_permission(l.id,''bookings.view'') IS TRUE' IN v_definition)>0
    AND (length(v_definition)-length(replace(v_definition,v_canonical_entry,'')))/length(v_canonical_entry)=1 THEN
    -- The source's already branch-filtered global list keeps its existing scope.
    EXECUTE replace(v_definition,v_canonical_entry,v_canonical_guard);
  ELSE
    RAISE EXCEPTION 'UNREVIEWED_BOOKING_LIST_PREIMAGE' USING ERRCODE='55000';
  END IF;

  v_function:=to_regprocedure('public.get_lounge_bookings_page(uuid,integer,integer)');
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid=v_function
    AND p.prosecdef AND p.prorettype='jsonb'::regtype
    AND p.proargnames=ARRAY['p_lounge_id','p_page','p_page_size']::text[]
    AND p.proconfig @> ARRAY['search_path=""']::text[]) THEN
    RAISE EXCEPTION 'UNSUPPORTED_BOOKING_PAGE_SIGNATURE' USING ERRCODE='55000';
  END IF;
  SELECT replace(pg_catalog.pg_get_functiondef(v_function),chr(13),'') INTO v_definition;
  IF position('booking_read_branch_guard_v1' IN v_definition)>0 THEN
    IF position(v_page_guard IN v_definition)=0 THEN
      RAISE EXCEPTION 'INCOMPATIBLE_BOOKING_PAGE_GUARD' USING ERRCODE='55000';
    END IF;
  ELSIF (length(v_definition)-length(replace(v_definition,v_page_entry,'')))/length(v_page_entry)=1 THEN
    EXECUTE replace(v_definition,v_page_entry,v_page_guard);
  ELSE
    RAISE EXCEPTION 'UNREVIEWED_BOOKING_PAGE_PREIMAGE' USING ERRCODE='55000';
  END IF;
END;
$migration$;
REVOKE EXECUTE ON FUNCTION public.get_all_bookings_admin(uuid,text,integer,integer,text,text,date)
  FROM PUBLIC,anon;
REVOKE EXECUTE ON FUNCTION public.get_lounge_bookings_page(uuid,integer,integer)
  FROM PUBLIC,anon;
COMMIT;
