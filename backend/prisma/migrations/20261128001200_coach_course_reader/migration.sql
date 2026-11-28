BEGIN;

DROP FUNCTION public.course_reader(uuid);
CREATE FUNCTION public.course_reader(p_course uuid, p_student uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE learner uuid;
BEGIN
  IF p_student IS NOT NULL THEN
    SELECT s.id INTO learner FROM public.students s
    JOIN public.coaches co ON co.center_id = s.center_id AND co.user_id = auth.uid()
    JOIN public.enrollments e ON e.student_id = s.id AND e.course_id = p_course
    WHERE s.id = p_student;
    IF learner IS NULL THEN
      RAISE EXCEPTION 'Student course unavailable.' USING ERRCODE = '42501';
    END IF;
  ELSE
    SELECT s.id INTO learner FROM public.students s
    JOIN public.enrollments e ON e.student_id = s.id AND e.course_id = p_course
    WHERE s.user_id = auth.uid();
    IF learner IS NULL AND NOT public.is_link_admin() THEN
      RAISE EXCEPTION 'Enrollment required.' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN (SELECT jsonb_build_object('total', c.total_lessons,
    'lessons', coalesce((SELECT jsonb_agg(to_jsonb(l) ORDER BY position)
      FROM public.course_lessons l WHERE course_id = c.id), '[]'),
    'completed', coalesce((SELECT jsonb_agg(position ORDER BY position)
      FROM public.lesson_completions WHERE student_id = learner AND course_id = c.id), '[]'))
    FROM public.courses c WHERE c.id = p_course);
END;
$$;
REVOKE ALL ON FUNCTION public.course_reader(uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.course_reader(uuid,uuid) TO authenticated;
NOTIFY pgrst, 'reload schema';

COMMIT;
