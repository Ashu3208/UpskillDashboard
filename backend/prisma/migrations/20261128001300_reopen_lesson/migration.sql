BEGIN;

CREATE FUNCTION public.reopen_course_lesson(p_course uuid, p_position integer) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE learner uuid;
BEGIN
  -- Serialize with completion on the same enrollment, including retries from another tab.
  SELECT e.student_id INTO learner
  FROM public.enrollments e JOIN public.students s ON s.id = e.student_id
  WHERE s.user_id = auth.uid() AND e.course_id = p_course
  FOR UPDATE OF e;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Enrollment required.' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.lesson_completions
  WHERE student_id = learner AND course_id = p_course AND position = p_position;
  IF FOUND THEN
    UPDATE public.enrollments SET completed_lessons = completed_lessons - 1
    WHERE student_id = learner AND course_id = p_course;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.reopen_course_lesson(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reopen_course_lesson(uuid, integer) TO authenticated;
NOTIFY pgrst, 'reload schema';

COMMIT;
