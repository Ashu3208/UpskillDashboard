BEGIN;

-- Only the Auth Admin API or the project owner can grant this app metadata.
CREATE FUNCTION public.is_link_admin() RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  RETURN EXISTS (
    SELECT FROM auth.users WHERE id = auth.uid()
      AND raw_app_meta_data @> '{"upskill_admin":true}'::jsonb
  );
END;
$$;

CREATE FUNCTION public.my_upskill_access() RETURNS jsonb
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = '' AS $$
  SELECT CASE WHEN public.is_link_admin() THEN jsonb_build_object('role', 'admin')
    ELSE coalesce(
      (SELECT jsonb_build_object('role', 'coach', 'center', c.name)
       FROM public.coaches co JOIN public.centers c ON c.id = co.center_id
       WHERE co.user_id = auth.uid()),
      (SELECT jsonb_build_object('role', 'learner', 'name', s.name, 'center', c.name)
       FROM public.students s JOIN public.centers c ON c.id = s.center_id WHERE s.user_id = auth.uid()),
      jsonb_build_object('role','pending'))
    END
$$;

CREATE FUNCTION public.account_link_options() RETURNS jsonb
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
      WHERE s.user_id IS NULL), '[]'::jsonb)
  );
END;
$$;

CREATE FUNCTION public.link_upskill_account(p_email text, p_role text, p_target uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  target_user uuid;
BEGIN
  IF NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;

  -- Lock the identity before checking either assignment table. Two admins cannot
  -- assign the same account to different roles at the same time.
  SELECT id INTO target_user FROM auth.users
  WHERE lower(email) = lower(btrim(p_email)) AND email_confirmed_at IS NOT NULL
    AND deleted_at IS NULL AND NOT coalesce(raw_app_meta_data @> '{"upskill_admin":true}'::jsonb, false)
  FOR UPDATE;
  IF target_user IS NULL THEN
    RAISE EXCEPTION 'No eligible confirmed account found for that email.';
  END IF;
  IF EXISTS (SELECT FROM public.students WHERE user_id = target_user)
     OR EXISTS (SELECT FROM public.coaches WHERE user_id = target_user) THEN
    RAISE EXCEPTION 'This account already has an assignment.';
  END IF;

  IF p_role = 'learner' THEN
    UPDATE public.students SET user_id = target_user WHERE id = p_target AND user_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'This learner record is no longer available.'; END IF;
  ELSIF p_role = 'coach' THEN
    INSERT INTO public.coaches (user_id, center_id)
      SELECT target_user, id FROM public.centers WHERE id = p_target;
    IF NOT FOUND THEN RAISE EXCEPTION 'This center is no longer available.'; END IF;
  ELSE
    RAISE EXCEPTION 'Choose learner or coach.';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.is_link_admin(), public.my_upskill_access(), public.account_link_options(),
  public.link_upskill_account(text, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_link_admin(), public.my_upskill_access(), public.account_link_options(),
  public.link_upskill_account(text, text, uuid) TO authenticated;
COMMIT;
