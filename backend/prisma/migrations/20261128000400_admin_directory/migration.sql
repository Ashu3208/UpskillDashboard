BEGIN;
CREATE TABLE public.login_contacts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 160),
  email text NOT NULL UNIQUE CHECK (email = lower(btrim(email)) AND length(email) BETWEEN 3 AND 320)
);
ALTER TABLE public.login_contacts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.login_contacts FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT (email, name), UPDATE (email, name) ON public.login_contacts TO authenticated;
CREATE POLICY admin_read_contacts ON public.login_contacts FOR SELECT TO authenticated USING ((SELECT public.is_link_admin()));
CREATE POLICY admin_add_contacts ON public.login_contacts FOR INSERT TO authenticated WITH CHECK ((SELECT public.is_link_admin()));
CREATE POLICY admin_edit_contacts ON public.login_contacts FOR UPDATE TO authenticated
USING ((SELECT public.is_link_admin())) WITH CHECK ((SELECT public.is_link_admin()));

-- The directory is organization-wide. Every request checks server-managed admin access
-- before reading the limited identity fields used in the people lists.
CREATE FUNCTION public.admin_directory() RETURNS jsonb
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
    'contacts', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'email', email) ORDER BY name, email), '[]') FROM public.login_contacts)
  ) INTO result;
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_directory() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_directory() TO authenticated;
COMMIT;
