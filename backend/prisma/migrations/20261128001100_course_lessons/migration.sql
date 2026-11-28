BEGIN;

CREATE TABLE public.course_lessons (
  course_id uuid NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  position integer NOT NULL CHECK (position > 0),
  title text NOT NULL DEFAULT '',
  duration_minutes integer CHECK (duration_minutes > 0),
  body text NOT NULL DEFAULT '',
  revision integer NOT NULL DEFAULT 1,
  PRIMARY KEY (course_id, position)
);
CREATE TABLE public.lesson_completions (
  student_id uuid NOT NULL,
  course_id uuid NOT NULL,
  position integer NOT NULL CHECK (position > 0),
  PRIMARY KEY (student_id, course_id, position),
  FOREIGN KEY (student_id, course_id) REFERENCES public.enrollments(student_id, course_id) ON DELETE CASCADE
);
ALTER TABLE public.course_lessons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lesson_completions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.course_lessons, public.lesson_completions FROM PUBLIC, anon, authenticated;

-- Existing imports supplied a count without lesson identifiers. Preserve that
-- history as a completed prefix, including when the demo seed runs after deploy.
LOCK TABLE public.enrollments IN SHARE ROW EXCLUSIVE MODE;
INSERT INTO public.lesson_completions SELECT e.student_id, e.course_id, n
FROM public.enrollments e CROSS JOIN LATERAL generate_series(1, e.completed_lessons) AS n;
CREATE FUNCTION public.initialize_lesson_completions() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  INSERT INTO public.lesson_completions SELECT NEW.student_id, NEW.course_id, n FROM generate_series(1, NEW.completed_lessons) AS n;
  RETURN NEW;
END;
$$;
CREATE TRIGGER initialize_lesson_completions AFTER INSERT ON public.enrollments
FOR EACH ROW WHEN (NEW.completed_lessons > 0) EXECUTE FUNCTION public.initialize_lesson_completions();
REVOKE ALL ON FUNCTION public.initialize_lesson_completions() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.check_course_total() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF EXISTS (SELECT FROM public.enrollments WHERE course_id=NEW.id AND completed_lessons>NEW.total_lessons)
    OR EXISTS (SELECT FROM public.course_lessons WHERE course_id=NEW.id AND position>NEW.total_lessons)
    OR EXISTS (SELECT FROM public.lesson_completions WHERE course_id=NEW.id AND position>NEW.total_lessons) THEN
    RAISE EXCEPTION 'Course total would remove existing lesson content or progress.' USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.course_reader(p_course uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE learner uuid;
BEGIN
  SELECT s.id INTO learner FROM public.students s JOIN public.enrollments e ON e.student_id=s.id
    WHERE s.user_id=auth.uid() AND e.course_id=p_course;
  IF learner IS NULL AND NOT public.is_link_admin() THEN
    RAISE EXCEPTION 'Enrollment required.' USING ERRCODE='42501';
  END IF;
  RETURN (SELECT jsonb_build_object('total',c.total_lessons,
    'lessons',coalesce((SELECT jsonb_agg(to_jsonb(l) ORDER BY position) FROM public.course_lessons l WHERE course_id=c.id),'[]'),
    'completed',coalesce((SELECT jsonb_agg(position ORDER BY position) FROM public.lesson_completions WHERE student_id=learner AND course_id=c.id),'[]'))
    FROM public.courses c WHERE c.id=p_course);
END;
$$;

CREATE FUNCTION public.admin_save_lesson(p_course uuid,p_position integer,p_title text,p_minutes integer,p_body text,p_revision integer)
RETURNS public.course_lessons LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE saved public.course_lessons;
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE='42501'; END IF;
  PERFORM 1 FROM public.courses WHERE id=p_course AND p_position BETWEEN 1 AND total_lessons FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This lesson slot is unavailable.'; END IF;
  IF p_revision=0 THEN
    INSERT INTO public.course_lessons(course_id,position,title,duration_minutes,body)
      VALUES(p_course,p_position,btrim(p_title),p_minutes,p_body) ON CONFLICT DO NOTHING RETURNING * INTO saved;
  ELSE
    UPDATE public.course_lessons SET title=btrim(p_title),duration_minutes=p_minutes,body=p_body,revision=revision+1
      WHERE course_id=p_course AND position=p_position AND revision=p_revision RETURNING * INTO saved;
  END IF;
  IF NOT FOUND THEN RAISE EXCEPTION 'This lesson has changed. Reopen it before saving.'; END IF;
  RETURN saved;
END;
$$;

CREATE FUNCTION public.complete_course_lesson(p_course uuid,p_position integer) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE learner uuid;
BEGIN
  SELECT e.student_id INTO learner FROM public.enrollments e JOIN public.students s ON s.id=e.student_id
    WHERE s.user_id=auth.uid() AND e.course_id=p_course FOR UPDATE OF e;
  IF NOT FOUND THEN RAISE EXCEPTION 'Enrollment required.' USING ERRCODE='42501'; END IF;
  IF EXISTS (SELECT FROM public.lesson_completions WHERE student_id=learner AND course_id=p_course AND position=p_position) THEN RETURN; END IF;
  PERFORM 1 FROM public.course_lessons WHERE course_id=p_course AND position=p_position AND body ~ '[^[:space:]]' FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This lesson is yet to be added.'; END IF;
  INSERT INTO public.lesson_completions VALUES(learner,p_course,p_position);
  UPDATE public.enrollments SET completed_lessons=completed_lessons+1 WHERE student_id=learner AND course_id=p_course;
  INSERT INTO public.learning_activity(student_id,course_id,occurred_at) VALUES(learner,p_course,clock_timestamp());
END;
$$;
-- Supersede the count-only action in older clients.
REVOKE EXECUTE ON FUNCTION public.record_lesson(uuid,integer) FROM authenticated;

GRANT INSERT (name) ON public.centers TO authenticated;
CREATE POLICY admin_add_center ON public.centers FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.is_link_admin()) AND name ~ '[^[:space:]]');

CREATE FUNCTION public.admin_rename_entry(p_kind text,p_id uuid,p_name text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE label text := btrim(p_name); address text;
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE='42501'; END IF;
  IF label IS NULL OR label !~ '[^[:space:]]' THEN RAISE EXCEPTION 'Enter a name.'; END IF;
  CASE p_kind
    WHEN 'centers' THEN UPDATE public.centers SET name=label WHERE id=p_id;
    WHEN 'students' THEN UPDATE public.students SET name=label WHERE id=p_id;
    WHEN 'courses' THEN UPDATE public.courses SET title=label WHERE id=p_id;
    WHEN 'skills' THEN
      label := regexp_replace(lower(label),'[[:space:]]+','-','g');
      IF label !~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN RAISE EXCEPTION 'Use letters, numbers, spaces, or hyphens.'; END IF;
      UPDATE public.skills SET slug=label WHERE id=p_id;
    WHEN 'contacts' THEN UPDATE public.login_contacts SET name=label WHERE id=p_id;
    WHEN 'coaches','pending_coaches' THEN
      IF p_kind='coaches' THEN
        SELECT lower(u.email) INTO address FROM public.coaches c JOIN auth.users u ON u.id=c.user_id WHERE c.user_id=p_id;
      ELSE
        SELECT email INTO address FROM public.pending_assignments WHERE id=p_id AND center_id IS NOT NULL;
      END IF;
      IF NOT FOUND THEN RAISE EXCEPTION 'This assignment has changed. Refresh the directory.'; END IF;
      INSERT INTO public.login_contacts(email,name) VALUES(address,label) ON CONFLICT (email) DO UPDATE SET name=excluded.name;
    ELSE RAISE EXCEPTION 'Unknown directory entry.';
  END CASE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This entry is no longer available.'; END IF;
END;
$$;
CREATE FUNCTION public.admin_student_progress(p_student uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT public.is_link_admin() THEN RAISE EXCEPTION 'Administrator access required.' USING ERRCODE='42501'; END IF;
  RETURN public.learning_dashboard(p_student);
END;
$$;
REVOKE ALL ON FUNCTION public.course_reader(uuid),public.complete_course_lesson(uuid,integer),public.admin_save_lesson(uuid,integer,text,integer,text,integer),public.admin_rename_entry(text,uuid,text),public.admin_student_progress(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.course_reader(uuid),public.complete_course_lesson(uuid,integer),public.admin_save_lesson(uuid,integer,text,integer,text,integer),public.admin_rename_entry(text,uuid,text),public.admin_student_progress(uuid) TO authenticated;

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
      SELECT s.id, s.name, s.center_id, c.name AS center, u.email, s.user_id IS NOT NULL AS linked
      FROM public.students s JOIN public.centers c ON c.id = s.center_id LEFT JOIN auth.users u ON u.id = s.user_id
    ) rows),
    'coaches', (SELECT coalesce(jsonb_agg(to_jsonb(rows) ORDER BY rows.name, rows.id), '[]') FROM (
      SELECT co.user_id AS id, coalesce(l.name, nullif(u.raw_user_meta_data->>'name',''), split_part(u.email,'@',1)) AS name,
        u.email, co.center_id, c.name AS center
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

COMMIT;
