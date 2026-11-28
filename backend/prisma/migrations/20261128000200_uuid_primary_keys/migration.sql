BEGIN;
-- Prevent writes between taking the ID mapping and rebuilding its foreign keys.
LOCK TABLE public.centers, public.coaches, public.students, public.skills, public.courses,
  public.course_skills, public.course_prerequisites, public.student_goals, public.enrollments,
  public.learning_activity IN ACCESS EXCLUSIVE MODE;

-- Demo IDs must match a fresh seed. Map every other existing row once and reuse
-- that mapping for its children. This table disappears when the transaction ends.
CREATE TEMP TABLE id_map (
  entity text NOT NULL, old_key text NOT NULL, new_id uuid NOT NULL,
  PRIMARY KEY (entity, old_key), UNIQUE (entity, new_id)
) ON COMMIT DROP;
INSERT INTO id_map VALUES

  ('center', 'main', '11a54086-b765-417f-818b-e8de1cb2c394'),
  ('student', 's1', 'd5072e09-5962-45d7-9124-199fedfeacbb'),
  ('student', 's2', '5c660bdb-84c6-4275-b2b5-e470934f3ba5'),
  ('student', 's3', 'fe89c039-2b01-430d-bb05-b20b634fc20e'),
  ('course', 'c1', '1d89413c-dd8e-45ab-ae65-15579995d77d'),
  ('course', 'c2', '384ee0b8-3c5f-430f-8b9f-16501b2e8a0c'),
  ('course', 'c3', '28c890ed-9746-4ea1-8c7e-846303fc113c'),
  ('course', 'c4', 'e63ce10d-cf9a-4bcd-8d17-62542aa335a1'),
  ('course', 'c5', 'f08811ff-d764-4b27-b036-78973978275a'),
  ('course', 'c6', 'cc0aa619-28ba-4b7f-99e6-44fcb0c6e7e6');

INSERT INTO id_map
SELECT 'center', id, CASE WHEN id ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN id::uuid ELSE gen_random_uuid() END
FROM public.centers WHERE NOT EXISTS (
  SELECT FROM id_map WHERE entity = 'center' AND old_key = centers.id
);

INSERT INTO id_map
SELECT 'student', id, CASE WHEN id ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN id::uuid ELSE gen_random_uuid() END
FROM public.students WHERE NOT EXISTS (
  SELECT FROM id_map WHERE entity = 'student' AND old_key = students.id
);

INSERT INTO id_map
SELECT 'course', id, CASE WHEN id ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN id::uuid ELSE gen_random_uuid() END
FROM public.courses WHERE NOT EXISTS (
  SELECT FROM id_map WHERE entity = 'course' AND old_key = courses.id
);

ALTER TABLE public.skills ADD COLUMN id uuid NOT NULL DEFAULT gen_random_uuid();
INSERT INTO id_map SELECT 'skill', slug, id FROM public.skills;

CREATE FUNCTION pg_temp.mapped_id(kind text, old_value text) RETURNS uuid
LANGUAGE sql STABLE STRICT AS $$
  SELECT new_id FROM pg_temp.id_map WHERE entity = kind AND old_key = old_value
$$;

DROP VIEW public.earned_skills, public.student_activity_7d, public.enrollment_status;
DROP TRIGGER check_enrollment_progress ON public.enrollments;

DROP POLICY read_visible_students ON public.students;

DROP POLICY read_own_center ON public.centers;

DROP POLICY read_goals ON public.student_goals;

DROP POLICY add_own_goal ON public.student_goals;

DROP POLICY remove_own_goal ON public.student_goals;

DROP POLICY read_enrollments ON public.enrollments;

DROP POLICY read_activity ON public.learning_activity;

DROP POLICY enroll_eligible_students ON public.enrollments;

DROP FUNCTION public.prerequisites_met(text, text);

ALTER TABLE public.coaches DROP CONSTRAINT coaches_center_id_fkey;

ALTER TABLE public.students DROP CONSTRAINT students_center_id_fkey;

ALTER TABLE public.course_skills DROP CONSTRAINT course_skills_course_id_fkey;

ALTER TABLE public.course_skills DROP CONSTRAINT course_skills_skill_slug_fkey;

ALTER TABLE public.course_prerequisites DROP CONSTRAINT course_prerequisites_course_id_fkey;

ALTER TABLE public.course_prerequisites DROP CONSTRAINT course_prerequisites_prerequisite_id_fkey;

ALTER TABLE public.student_goals DROP CONSTRAINT student_goals_student_id_fkey;

ALTER TABLE public.student_goals DROP CONSTRAINT student_goals_skill_slug_fkey;

ALTER TABLE public.enrollments DROP CONSTRAINT enrollments_student_id_fkey;

ALTER TABLE public.enrollments DROP CONSTRAINT enrollments_course_id_fkey;

ALTER TABLE public.learning_activity DROP CONSTRAINT learning_activity_student_id_course_id_fkey;

ALTER TABLE public.skills DROP CONSTRAINT skills_pkey;
ALTER TABLE public.skills ADD PRIMARY KEY (id);
CREATE UNIQUE INDEX skills_slug_key ON public.skills(slug);
ALTER TABLE public.course_skills RENAME COLUMN skill_slug TO skill_id;
ALTER TABLE public.student_goals RENAME COLUMN skill_slug TO skill_id;

ALTER TABLE public.centers
  ALTER COLUMN id TYPE uuid USING pg_temp.mapped_id('center', id),
  ALTER COLUMN id SET DEFAULT gen_random_uuid();

ALTER TABLE public.students
  ALTER COLUMN id TYPE uuid USING pg_temp.mapped_id('student', id),
  ALTER COLUMN center_id TYPE uuid USING pg_temp.mapped_id('center', center_id),
  ALTER COLUMN id SET DEFAULT gen_random_uuid();

ALTER TABLE public.coaches
  ALTER COLUMN center_id TYPE uuid USING pg_temp.mapped_id('center', center_id);

ALTER TABLE public.courses
  ALTER COLUMN id TYPE uuid USING pg_temp.mapped_id('course', id),
  ALTER COLUMN id SET DEFAULT gen_random_uuid();

ALTER TABLE public.course_skills
  ALTER COLUMN course_id TYPE uuid USING pg_temp.mapped_id('course', course_id),
  ALTER COLUMN skill_id TYPE uuid USING pg_temp.mapped_id('skill', skill_id);

ALTER TABLE public.course_prerequisites
  ALTER COLUMN course_id TYPE uuid USING pg_temp.mapped_id('course', course_id),
  ALTER COLUMN prerequisite_id TYPE uuid USING pg_temp.mapped_id('course', prerequisite_id);

ALTER TABLE public.student_goals
  ALTER COLUMN student_id TYPE uuid USING pg_temp.mapped_id('student', student_id),
  ALTER COLUMN skill_id TYPE uuid USING pg_temp.mapped_id('skill', skill_id);

ALTER TABLE public.enrollments
  ALTER COLUMN student_id TYPE uuid USING pg_temp.mapped_id('student', student_id),
  ALTER COLUMN course_id TYPE uuid USING pg_temp.mapped_id('course', course_id);

ALTER TABLE public.learning_activity
  ALTER COLUMN student_id TYPE uuid USING pg_temp.mapped_id('student', student_id),
  ALTER COLUMN course_id TYPE uuid USING pg_temp.mapped_id('course', course_id);

ALTER TABLE "coaches" ADD CONSTRAINT "coaches_center_id_fkey" FOREIGN KEY ("center_id") REFERENCES "centers"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "students" ADD CONSTRAINT "students_center_id_fkey" FOREIGN KEY ("center_id") REFERENCES "centers"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_skill_id_fkey" FOREIGN KEY ("skill_id") REFERENCES "skills"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_prerequisite_id_fkey" FOREIGN KEY ("prerequisite_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "student_goals" ADD CONSTRAINT "student_goals_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "students"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "student_goals" ADD CONSTRAINT "student_goals_skill_id_fkey" FOREIGN KEY ("skill_id") REFERENCES "skills"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "students"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

ALTER TABLE "learning_activity" ADD CONSTRAINT "learning_activity_student_id_course_id_fkey" FOREIGN KEY ("student_id", "course_id") REFERENCES "enrollments"("student_id", "course_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

create trigger check_enrollment_progress before insert or update of course_id, completed_lessons
on public.enrollments for each row execute function public.check_enrollment_progress();

create policy read_visible_students on public.students for select to authenticated
using (user_id = (select auth.uid()) or center_id in (select center_id from public.coaches));

create policy read_own_center on public.centers for select to authenticated
using (id in (select center_id from public.coaches)
       or id in (select center_id from public.students where user_id = (select auth.uid())));

create policy read_goals on public.student_goals for select to authenticated
using (student_id in (select id from public.students));

create policy add_own_goal on public.student_goals for insert to authenticated
with check (student_id in (select id from public.students where user_id = (select auth.uid())));

create policy remove_own_goal on public.student_goals for delete to authenticated
using (student_id in (select id from public.students where user_id = (select auth.uid())));

create policy read_enrollments on public.enrollments for select to authenticated
using (student_id in (select id from public.students));

create policy read_activity on public.learning_activity for select to authenticated
using (student_id in (select id from public.students));

create function public.prerequisites_met(p_student_id uuid, p_course_id uuid)
returns boolean language sql stable security invoker set search_path = '' as $$
  select exists (select 1 from public.students where id = p_student_id)
    and exists (select 1 from public.courses where id = p_course_id)
    and not exists (
      select 1 from public.course_prerequisites p
      join public.courses required on required.id = p.prerequisite_id
      left join public.enrollments e
        on e.course_id = p.prerequisite_id and e.student_id = p_student_id
      where p.course_id = p_course_id
        and (e.completed_lessons is null or e.completed_lessons < required.total_lessons)
    );
$$;

create policy enroll_eligible_students on public.enrollments for insert to authenticated
with check (public.prerequisites_met(student_id, course_id));

create view public.enrollment_status with (security_invoker = true) as
select e.student_id, e.course_id, e.enrolled_at, e.completed_lessons, c.total_lessons,
       round(100.0 * e.completed_lessons / c.total_lessons, 1) as percent_complete,
       activity.last_active_at,
       case when e.completed_lessons = c.total_lessons then 'completed'
            when coalesce(activity.last_active_at, e.enrolled_at) < now() - interval '72 hours' then 'at_risk'
            else 'on_track' end as status
from public.enrollments e
join public.courses c on c.id = e.course_id
left join lateral (
  select max(a.occurred_at) as last_active_at from public.learning_activity a
  where a.student_id = e.student_id and a.course_id = e.course_id
) activity on true;

create view public.earned_skills with (security_invoker = true) as
select distinct e.student_id, cs.skill_id, s.slug as skill_slug from public.enrollments e
join public.courses c on c.id = e.course_id
join public.course_skills cs on cs.course_id = e.course_id
join public.skills s on s.id = cs.skill_id
where 5::bigint * e.completed_lessons >= 4::bigint * c.total_lessons;

-- The seed uses +05:30. Define a reporting day in Asia/Kolkata for this org.
create view public.student_activity_7d with (security_invoker = true) as
select s.id as student_id,
       count(distinct (a.occurred_at at time zone 'Asia/Kolkata')::date) as active_days
from public.students s
left join public.learning_activity a on a.student_id = s.id
  and a.occurred_at >= (((now() at time zone 'Asia/Kolkata')::date - 6)::timestamp at time zone 'Asia/Kolkata')
  and a.occurred_at <= now()
group by s.id;

REVOKE ALL ON public.enrollment_status, public.earned_skills, public.student_activity_7d FROM public, anon, authenticated;
GRANT SELECT ON public.enrollment_status, public.earned_skills, public.student_activity_7d TO authenticated;
REVOKE ALL ON FUNCTION public.prerequisites_met(uuid, uuid) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prerequisites_met(uuid, uuid) TO authenticated;

COMMIT;
