BEGIN;

CREATE FUNCTION public.create_and_link_learner(p_email text, p_name text, p_center_id uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  learner_id uuid;
  learner_name text := regexp_replace(p_name, '^[[:space:]]+|[[:space:]]+$', '', 'g');
BEGIN
  IF NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;
  IF learner_name IS NULL OR learner_name = '' THEN
    RAISE EXCEPTION 'Enter a learner name.';
  END IF;
  PERFORM 1 FROM public.centers WHERE id = p_center_id FOR KEY SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This center is no longer available.'; END IF;

  INSERT INTO public.students(name, center_id) VALUES (learner_name, p_center_id)
    RETURNING id INTO learner_id;
  -- A refused assignment also rolls back the new student.
  RETURN public.link_upskill_account(p_email, 'learner', learner_id);
END;
$$;

REVOKE ALL ON FUNCTION public.create_and_link_learner(text, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_and_link_learner(text, text, uuid) TO authenticated;

COMMIT;
