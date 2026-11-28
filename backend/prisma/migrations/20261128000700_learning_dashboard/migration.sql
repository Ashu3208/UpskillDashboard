BEGIN;

CREATE VIEW public.learning_roster WITH (security_invoker = true) AS
SELECT s.id, s.name, count(e.course_id) FILTER (WHERE e.status = 'at_risk') AS at_risk_courses
FROM public.students s LEFT JOIN public.enrollment_status e ON e.student_id = s.id
GROUP BY s.id;
REVOKE ALL ON public.learning_roster FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.learning_roster TO authenticated;

-- One snapshot keeps progress, goals, and the next recommendation in sync.
CREATE FUNCTION public.learning_dashboard(p_student_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = '' AS $$
  WITH RECURSIVE goals AS (
    SELECT skill_id FROM public.student_goals WHERE student_id = p_student_id
  ), progress AS (
    SELECT e.*, c.title FROM public.enrollment_status e JOIN public.courses c ON c.id = e.course_id
    WHERE e.student_id = p_student_id
  ), goal_courses AS (
    SELECT cs.course_id, s.slug FROM goals g JOIN public.skills s ON s.id = g.skill_id
    JOIN public.course_skills cs ON cs.skill_id = g.skill_id
    WHERE NOT EXISTS (SELECT FROM public.earned_skills es WHERE es.student_id = p_student_id AND es.skill_id = g.skill_id)
  ), goal_paths(course_id, slug) AS (
    SELECT course_id, slug FROM goal_courses
    UNION
    SELECT p.prerequisite_id, gp.slug FROM goal_paths gp
    JOIN public.course_prerequisites p ON p.course_id = gp.course_id
  ), candidates AS (
    SELECT c.id, c.title, c.total_lessons,
      ARRAY(SELECT slug FROM goal_courses WHERE course_id = c.id ORDER BY slug) AS teaches,
      ARRAY(SELECT slug FROM goal_paths WHERE course_id = c.id ORDER BY slug) AS supports
    FROM public.courses c
    WHERE NOT EXISTS (SELECT FROM progress WHERE course_id = c.id)
      AND public.prerequisites_met(p_student_id, c.id)
  )
  SELECT jsonb_build_object(
    'active_days', a.active_days,
    'skills', coalesce((SELECT jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug,
      'goal', g.skill_id IS NOT NULL, 'earned', es.skill_id IS NOT NULL) ORDER BY s.slug)
      FROM public.skills s LEFT JOIN goals g ON g.skill_id = s.id
      LEFT JOIN public.earned_skills es ON es.skill_id = s.id AND es.student_id = p_student_id), '[]'),
    'courses', coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY
      CASE status WHEN 'at_risk' THEN 0 WHEN 'on_track' THEN 1 ELSE 2 END, title, course_id)
      FROM progress p), '[]'),
    'next', (SELECT to_jsonb(c) FROM candidates c ORDER BY cardinality(teaches) DESC,
      cardinality(supports) DESC, total_lessons, title, id LIMIT 1)
  ) FROM public.student_activity_7d a WHERE a.student_id = p_student_id;
$$;

-- The expected lesson count makes a repeated click or network retry safe.
CREATE FUNCTION public.record_lesson(p_course_id uuid, p_expected_lessons integer) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  learner uuid;
BEGIN
  SELECT id INTO learner FROM public.students WHERE user_id = auth.uid() FOR SHARE;
  IF learner IS NULL THEN RAISE EXCEPTION 'Learner access required.' USING ERRCODE = '42501'; END IF;
  UPDATE public.enrollments e SET completed_lessons = e.completed_lessons + 1
  FROM public.courses c WHERE e.student_id = learner AND e.course_id = p_course_id AND c.id = e.course_id
    AND e.completed_lessons = p_expected_lessons AND e.completed_lessons < c.total_lessons;
  IF NOT FOUND THEN RAISE EXCEPTION 'Progress changed. Check the current lesson count before recording another lesson.'; END IF;
  INSERT INTO public.learning_activity(student_id, course_id, occurred_at)
    VALUES (learner, p_course_id, clock_timestamp());
END;
$$;
REVOKE ALL ON FUNCTION public.learning_dashboard(uuid), public.record_lesson(uuid, integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.learning_dashboard(uuid), public.record_lesson(uuid, integer) TO authenticated;
COMMIT;
