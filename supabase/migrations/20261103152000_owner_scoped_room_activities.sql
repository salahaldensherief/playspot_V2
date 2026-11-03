-- Add owner-created activities to the existing catalogue, not a second engine.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

ALTER TABLE public.activity_types ADD COLUMN lounge_id uuid
  REFERENCES public.lounges(id) ON DELETE RESTRICT;
CREATE INDEX activity_types_lounge_id_idx ON public.activity_types(lounge_id)
  WHERE lounge_id IS NOT NULL;

CREATE FUNCTION public.save_owner_room_activity(p_lounge_id uuid,p_activity jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 v_actor uuid := private.require_active_booking_actor();
 v_id uuid := COALESCE(NULLIF(p_activity->>'id','')::uuid,gen_random_uuid());
 v_existing public.activity_types%ROWTYPE;
 v_saved public.activity_types%ROWTYPE;
 v_label text := btrim(p_activity->>'label');
 v_key text := btrim(p_activity->>'name');
 v_category text := COALESCE(NULLIF(p_activity->>'category',''),'other');
 v_pricing text := COALESCE(NULLIF(p_activity->>'pricing_model',''),'per_room_hour');
BEGIN
 IF EXISTS(SELECT 1 FROM auth.users WHERE id=v_actor
    AND (banned_until>now() OR deleted_at IS NOT NULL))
   OR NOT EXISTS(SELECT 1 FROM public.lounges WHERE id=p_lounge_id
      AND (owner_id=v_actor OR public.is_super_admin() IS TRUE)) THEN
   RAISE EXCEPTION 'ACTIVITY_OWNER_REQUIRED' USING ERRCODE='42501';
 END IF;
 IF p_activity IS NULL OR jsonb_typeof(p_activity)<>'object'
   OR v_label IS NULL OR length(v_label) NOT BETWEEN 1 AND 120
   OR v_key IS NULL OR length(v_key) NOT BETWEEN 1 AND 100
   OR v_category NOT IN ('console','pc','vr','simulator','table_sport',
      'board_game','arcade','entertainment','other')
   OR v_pricing NOT IN ('single_multi_hour','per_room_hour') THEN
   RAISE EXCEPTION 'ACTIVITY_INPUT_INVALID' USING ERRCODE='22023';
 END IF;
 SELECT * INTO v_existing FROM public.activity_types WHERE id=v_id FOR UPDATE;
 IF FOUND AND v_existing.lounge_id IS DISTINCT FROM p_lounge_id THEN
   RAISE EXCEPTION 'ACTIVITY_SCOPE_MISMATCH' USING ERRCODE='42501';
 END IF;
 -- Existing global catalogue keys stay unchanged. A UUID namespace avoids
 -- collisions between two owners choosing the same user-facing game/name.
 INSERT INTO public.activity_types(id,lounge_id,name,label,sort_order,category,
   icon_name,pricing_model,requires_screen,requires_controllers)
 VALUES(v_id,p_lounge_id,'owner_'||v_id::text,v_label,
   COALESCE((p_activity->>'sort_order')::integer,0),v_category,
   COALESCE(NULLIF(p_activity->>'icon_name',''),'category'),v_pricing,
   COALESCE((p_activity->>'requires_screen')::boolean,false),
   COALESCE((p_activity->>'requires_controllers')::boolean,false))
 ON CONFLICT(id) DO UPDATE SET label=EXCLUDED.label,sort_order=EXCLUDED.sort_order,
   category=EXCLUDED.category,icon_name=EXCLUDED.icon_name,
   pricing_model=EXCLUDED.pricing_model,requires_screen=EXCLUDED.requires_screen,
   requires_controllers=EXCLUDED.requires_controllers
 WHERE activity_types.lounge_id=p_lounge_id
 RETURNING * INTO v_saved;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'ACTIVITY_SCOPE_MISMATCH' USING ERRCODE='42501';
 END IF;
 RETURN to_jsonb(v_saved);
END;
$function$;
REVOKE ALL ON FUNCTION public.save_owner_room_activity(uuid,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.save_owner_room_activity(uuid,jsonb) TO authenticated;

-- All writers, including privileged room RPCs, must respect custom ownership.
CREATE FUNCTION private.enforce_room_activity_lounge_scope()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
BEGIN
 IF TG_TABLE_NAME='activity_types' THEN
   IF NEW.lounge_id IS DISTINCT FROM OLD.lounge_id THEN
     RAISE EXCEPTION 'ACTIVITY_SCOPE_IMMUTABLE' USING ERRCODE='23514';
   END IF;
 ELSIF TG_TABLE_NAME='rooms' THEN
   IF EXISTS(SELECT 1 FROM public.room_activities ra
     JOIN public.activity_types a ON a.id=ra.activity_type_id
     WHERE ra.room_id=NEW.id AND a.lounge_id IS NOT NULL
       AND a.lounge_id IS DISTINCT FROM NEW.lounge_id) THEN
     RAISE EXCEPTION 'ACTIVITY_ROOM_SCOPE_MISMATCH' USING ERRCODE='23514';
   END IF;
 ELSE
   IF EXISTS(SELECT 1 FROM public.activity_types a,public.rooms r
     WHERE a.id=NEW.activity_type_id AND r.id=NEW.room_id
       AND a.lounge_id IS NOT NULL AND a.lounge_id IS DISTINCT FROM r.lounge_id) THEN
     RAISE EXCEPTION 'ACTIVITY_ROOM_SCOPE_MISMATCH' USING ERRCODE='23514';
   END IF;
 END IF;
 RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.enforce_room_activity_lounge_scope() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER room_activity_lounge_scope BEFORE INSERT OR UPDATE ON public.room_activities
 FOR EACH ROW EXECUTE FUNCTION private.enforce_room_activity_lounge_scope();
CREATE TRIGGER room_activity_scope_on_room_move BEFORE UPDATE OF lounge_id ON public.rooms
 FOR EACH ROW EXECUTE FUNCTION private.enforce_room_activity_lounge_scope();
CREATE TRIGGER activity_owner_scope_immutable BEFORE UPDATE OF lounge_id ON public.activity_types
 FOR EACH ROW EXECUTE FUNCTION private.enforce_room_activity_lounge_scope();
NOTIFY pgrst,'reload schema';
COMMIT;
