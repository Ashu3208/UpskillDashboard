BEGIN;
CREATE TABLE public.pending_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text NOT NULL UNIQUE CHECK (email = lower(btrim(email)) AND length(email) <= 320),
  student_id uuid UNIQUE REFERENCES public.students(id) ON DELETE CASCADE,
  center_id uuid REFERENCES public.centers(id) ON DELETE CASCADE,
  CHECK (num_nonnulls(student_id, center_id) = 1)
);
ALTER TABLE public.pending_assignments ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.pending_assignments FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON public.pending_assignments TO authenticated;
CREATE POLICY admin_read_pending ON public.pending_assignments FOR SELECT TO authenticated USING ((SELECT public.is_link_admin()));
CREATE POLICY admin_cancel_pending ON public.pending_assignments FOR DELETE TO authenticated USING ((SELECT public.is_link_admin()));

-- Internal operation shared by admin linking and first sign-in. The caller has
-- locked the verified Auth identity. Removing the reservation and granting access
-- are part of the same transaction.
CREATE FUNCTION public.apply_pending_assignment(identity_id uuid, address text) RETURNS boolean
LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  assignment public.pending_assignments;
BEGIN
  DELETE FROM public.pending_assignments WHERE email = address RETURNING * INTO assignment;
  IF NOT FOUND THEN RETURN false; END IF;
  IF EXISTS (SELECT FROM public.students WHERE user_id = identity_id)
     OR EXISTS (SELECT FROM public.coaches WHERE user_id = identity_id) THEN
    RAISE EXCEPTION 'This account already has an assignment.';
  END IF;
  IF assignment.student_id IS NOT NULL THEN
    UPDATE public.students SET user_id = identity_id WHERE id = assignment.student_id AND user_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'This learner record is already linked.'; END IF;
  ELSE
    INSERT INTO public.coaches(user_id, center_id) VALUES (identity_id, assignment.center_id);
  END IF;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.apply_pending_assignment(uuid, text) FROM PUBLIC, anon, authenticated, service_role;

-- Return the result so the form can distinguish an active link from a reservation.
DROP FUNCTION public.link_upskill_account(text, text, uuid);
CREATE FUNCTION public.link_upskill_account(p_email text, p_role text, p_target uuid) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  address text := lower(btrim(p_email));
  identity_row record;
  prior public.pending_assignments;
  learner uuid;
  center uuid;
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501'; END IF;
  IF address IS NULL OR length(address) > 320 OR address !~ '^[^[:space:]@]+@[^[:space:]@]+$' THEN
    RAISE EXCEPTION 'Enter a valid email address.';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(address, 0));
  SELECT id, email_confirmed_at, raw_app_meta_data INTO identity_row FROM auth.users
    WHERE lower(email) = address AND deleted_at IS NULL FOR UPDATE;
  IF identity_row.raw_app_meta_data @> '{"upskill_admin":true}'::jsonb THEN
    RAISE EXCEPTION 'This is an administrator account.';
  END IF;
  IF EXISTS (SELECT FROM public.students WHERE user_id = identity_row.id)
     OR EXISTS (SELECT FROM public.coaches WHERE user_id = identity_row.id) THEN
    RAISE EXCEPTION 'This account already has an assignment.';
  END IF;
  IF p_role = 'learner' THEN
    SELECT id INTO learner FROM public.students WHERE id = p_target AND user_id IS NULL FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'This learner record is no longer available.'; END IF;
  ELSIF p_role = 'coach' THEN
    SELECT id INTO center FROM public.centers WHERE id = p_target FOR KEY SHARE;
    IF NOT FOUND THEN RAISE EXCEPTION 'This center is no longer available.'; END IF;
  ELSE
    RAISE EXCEPTION 'Choose learner or coach.';
  END IF;
  SELECT * INTO prior FROM public.pending_assignments WHERE email = address FOR UPDATE;
  IF FOUND THEN
    IF prior.student_id IS DISTINCT FROM learner OR prior.center_id IS DISTINCT FROM center THEN
      RAISE EXCEPTION 'This email has another pending link. Cancel that link first.';
    END IF;
  ELSE
    IF EXISTS (SELECT FROM public.pending_assignments WHERE student_id = learner) THEN
      RAISE EXCEPTION 'This learner already has a pending link.';
    END IF;
    INSERT INTO public.pending_assignments(email, student_id, center_id) VALUES(address, learner, center);
  END IF;
  IF identity_row.email_confirmed_at IS NOT NULL THEN
    PERFORM public.apply_pending_assignment(identity_row.id, address);
    RETURN 'linked';
  END IF;
  RETURN 'pending';
END;
$$;

-- Takes no email parameter: identity and confirmed address come from Supabase Auth.
CREATE FUNCTION public.activate_my_upskill_access() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  caller uuid := auth.uid();
  address text;
BEGIN
  SELECT lower(email) INTO address FROM auth.users WHERE id = caller AND email_confirmed_at IS NOT NULL
    AND deleted_at IS NULL AND NOT coalesce(raw_app_meta_data @> '{"upskill_admin":true}'::jsonb, false);
  IF EXISTS (SELECT FROM public.pending_assignments WHERE email = address) THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(address, 0));
    PERFORM 1 FROM auth.users WHERE id = caller AND lower(email) = address AND email_confirmed_at IS NOT NULL
      AND deleted_at IS NULL AND NOT coalesce(raw_app_meta_data @> '{"upskill_admin":true}'::jsonb, false) FOR UPDATE;
    IF FOUND THEN PERFORM public.apply_pending_assignment(caller, address); END IF;
  END IF;
  RETURN public.my_upskill_access();
END;
$$;

REVOKE ALL ON FUNCTION public.link_upskill_account(text, text, uuid), public.activate_my_upskill_access() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.link_upskill_account(text, text, uuid), public.activate_my_upskill_access() TO authenticated;
CREATE OR REPLACE FUNCTION public.account_link_options() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;
  RETURN jsonb_build_object(
    'centers', coalesce((SELECT jsonb_agg(jsonb_build_object('id', id, 'name', name) ORDER BY name, id)
      FROM public.centers), '[]'::jsonb),
    'learners', coalesce((SELECT jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'center', c.name)
      ORDER BY c.name, s.name, s.id) FROM public.students s JOIN public.centers c ON c.id = s.center_id
      WHERE s.user_id IS NULL AND NOT EXISTS (SELECT FROM public.pending_assignments p WHERE p.student_id = s.id)), '[]'::jsonb)
  );
END;
$$;

COMMIT;
