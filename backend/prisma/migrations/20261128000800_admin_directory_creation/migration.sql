BEGIN;

-- Before this migration a contact was saved only when an admin requested mail.
ALTER TABLE public.login_contacts ADD COLUMN login_requested boolean NOT NULL DEFAULT true;
ALTER TABLE public.login_contacts ALTER COLUMN login_requested SET DEFAULT false;
GRANT UPDATE (login_requested) ON public.login_contacts TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_directory() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  result jsonb;
BEGIN
  IF NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object(
    'students', (SELECT coalesce(jsonb_agg(to_jsonb(rows) ORDER BY rows.name, rows.id), '[]') FROM (
      SELECT s.id, s.name, c.name AS center, u.email, s.user_id IS NOT NULL AS linked
      FROM public.students s JOIN public.centers c ON c.id = s.center_id LEFT JOIN auth.users u ON u.id = s.user_id
    ) rows),
    'coaches', (SELECT coalesce(jsonb_agg(to_jsonb(rows) ORDER BY rows.name, rows.id), '[]') FROM (
      SELECT co.user_id AS id, coalesce(l.name, nullif(u.raw_user_meta_data->>'name',''), split_part(u.email,'@',1)) AS name,
        u.email, c.name AS center
      FROM public.coaches co JOIN public.centers c ON c.id = co.center_id JOIN auth.users u ON u.id = co.user_id
      LEFT JOIN public.login_contacts l ON l.email = lower(u.email)
    ) rows),
    'courses', (SELECT coalesce(jsonb_agg(to_jsonb(rows) ORDER BY rows.title, rows.id), '[]') FROM (
      SELECT c.id, c.title, c.total_lessons AS lessons,
        ARRAY(SELECT s.slug FROM public.course_skills cs JOIN public.skills s ON s.id = cs.skill_id WHERE cs.course_id = c.id ORDER BY s.slug) AS skills,
        ARRAY(SELECT other.title FROM public.course_prerequisites p JOIN public.courses other ON other.id = p.prerequisite_id
              WHERE p.course_id = c.id ORDER BY other.title) AS prerequisites FROM public.courses c
    ) rows),
    'skills', (SELECT coalesce(jsonb_agg(to_jsonb(rows) ORDER BY rows.slug), '[]') FROM (
      SELECT s.id, s.slug, ARRAY(SELECT c.title FROM public.course_skills cs JOIN public.courses c ON c.id = cs.course_id
        WHERE cs.skill_id = s.id ORDER BY c.title) AS courses FROM public.skills s
    ) rows),
    'centers', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name) ORDER BY name, id), '[]') FROM public.centers),
    'pending', (SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY p.email), '[]') FROM public.pending_assignments p),
    'contacts', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'email', email, 'login_requested', login_requested) ORDER BY name, email), '[]') FROM public.login_contacts)
  ) INTO result;
  RETURN result;
END;
$$;
CREATE FUNCTION public.admin_add_coach(p_name text, p_email text, p_center_id uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  result text;
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501'; END IF;
  result := public.link_upskill_account(p_email, 'coach', p_center_id);
  INSERT INTO public.login_contacts(name, email) VALUES (btrim(p_name), lower(btrim(p_email)))
    ON CONFLICT (email) DO UPDATE SET name = excluded.name;
  RETURN result;
END;
$$;

-- Newly created courses can reference only existing prerequisites. Course details
-- and join rows commit together, including when a referenced record has changed.
CREATE FUNCTION public.admin_add_course(p_title text, p_total_lessons integer, p_skills uuid[], p_prerequisites uuid[])
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  course_id uuid;
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501'; END IF;
  IF nullif(btrim(p_title), '') IS NULL THEN RAISE EXCEPTION 'Enter a course title.'; END IF;
  IF p_total_lessons IS NULL OR p_total_lessons < 1 THEN RAISE EXCEPTION 'Enter a positive lesson count.'; END IF;
  INSERT INTO public.courses(title, total_lessons) VALUES (btrim(p_title), p_total_lessons) RETURNING id INTO course_id;
  INSERT INTO public.course_skills(course_id, skill_id) SELECT DISTINCT course_id, id FROM unnest(p_skills) AS skill(id);
  INSERT INTO public.course_prerequisites(course_id, prerequisite_id) SELECT DISTINCT course_id, id FROM unnest(p_prerequisites) AS prerequisite(id);
END;
$$;
REVOKE ALL ON FUNCTION public.admin_add_course(text, integer, uuid[], uuid[]), public.admin_add_coach(text, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_add_course(text, integer, uuid[], uuid[]), public.admin_add_coach(text, text, uuid) TO authenticated;

GRANT INSERT (slug) ON public.skills TO authenticated;
CREATE POLICY admin_add_skill ON public.skills FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.is_link_admin()) AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$');
GRANT INSERT (name, center_id) ON public.students TO authenticated;
CREATE POLICY admin_add_student ON public.students FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.is_link_admin()) AND name ~ '[^[:space:]]');

COMMIT;
