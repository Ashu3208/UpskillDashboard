BEGIN;

CREATE OR REPLACE VIEW public.learning_roster WITH (security_invoker = true) AS
SELECT s.id, s.name,
       count(e.course_id) FILTER (WHERE e.status = 'at_risk') AS at_risk_courses,
       count(e.course_id) AS enrolled_courses,
       count(e.course_id) FILTER (WHERE e.status <> 'completed') AS unfinished_courses,
       max(e.last_active_at) AS last_active_at,
       a.active_days,
       (array_agg(c.title ORDER BY coalesce(e.last_active_at, e.enrolled_at), c.title, c.id)
         FILTER (WHERE e.status <> 'completed'))[1] AS review_course
FROM public.students s
JOIN public.student_activity_7d a ON a.student_id = s.id
LEFT JOIN public.enrollment_status e ON e.student_id = s.id
LEFT JOIN public.courses c ON c.id = e.course_id
GROUP BY s.id, a.active_days;

COMMIT;
