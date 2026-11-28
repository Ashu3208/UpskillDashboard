BEGIN;

CREATE FUNCTION public.admin_add_skill(p_slug text, p_courses uuid[])
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  new_skill_id uuid;
BEGIN
  IF NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;
  IF p_slug IS NULL OR p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN
    RAISE EXCEPTION 'Enter a valid skill name.';
  END IF;

  INSERT INTO public.skills(slug) VALUES (p_slug) RETURNING id INTO new_skill_id;
  INSERT INTO public.course_skills(course_id, skill_id)
    SELECT DISTINCT course_id, new_skill_id FROM unnest(p_courses) AS selected(course_id);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_add_skill(text, uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_add_skill(text, uuid[]) TO authenticated;
COMMIT;
