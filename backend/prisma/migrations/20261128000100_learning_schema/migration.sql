BEGIN;

-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateTable
CREATE TABLE "centers" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,

    CONSTRAINT "centers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "coaches" (
    "user_id" UUID NOT NULL,
    "center_id" TEXT NOT NULL,

    CONSTRAINT "coaches_pkey" PRIMARY KEY ("user_id")
);

-- CreateTable
CREATE TABLE "students" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "user_id" UUID,
    "center_id" TEXT NOT NULL,

    CONSTRAINT "students_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "skills" (
    "slug" TEXT NOT NULL,

    CONSTRAINT "skills_pkey" PRIMARY KEY ("slug")
);

-- CreateTable
CREATE TABLE "courses" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "total_lessons" INTEGER NOT NULL,

    CONSTRAINT "courses_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "course_skills" (
    "course_id" TEXT NOT NULL,
    "skill_slug" TEXT NOT NULL,

    CONSTRAINT "course_skills_pkey" PRIMARY KEY ("course_id","skill_slug")
);

-- CreateTable
CREATE TABLE "course_prerequisites" (
    "course_id" TEXT NOT NULL,
    "prerequisite_id" TEXT NOT NULL,

    CONSTRAINT "course_prerequisites_pkey" PRIMARY KEY ("course_id","prerequisite_id")
);

-- CreateTable
CREATE TABLE "student_goals" (
    "student_id" TEXT NOT NULL,
    "skill_slug" TEXT NOT NULL,

    CONSTRAINT "student_goals_pkey" PRIMARY KEY ("student_id","skill_slug")
);

-- CreateTable
CREATE TABLE "enrollments" (
    "student_id" TEXT NOT NULL,
    "course_id" TEXT NOT NULL,
    "enrolled_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completed_lessons" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "enrollments_pkey" PRIMARY KEY ("student_id","course_id")
);

-- CreateTable
CREATE TABLE "learning_activity" (
    "student_id" TEXT NOT NULL,
    "course_id" TEXT NOT NULL,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "learning_activity_pkey" PRIMARY KEY ("student_id","course_id","occurred_at")
);

-- CreateIndex
CREATE UNIQUE INDEX "students_user_id_key" ON "students"("user_id");

-- CreateIndex
CREATE INDEX "students_by_center" ON "students"("center_id");

-- CreateIndex
CREATE INDEX "enrollments_by_course" ON "enrollments"("course_id");

-- CreateIndex
CREATE INDEX "activity_by_student_time" ON "learning_activity"("student_id", "occurred_at");

-- AddForeignKey
ALTER TABLE "coaches" ADD CONSTRAINT "coaches_center_id_fkey" FOREIGN KEY ("center_id") REFERENCES "centers"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "students" ADD CONSTRAINT "students_center_id_fkey" FOREIGN KEY ("center_id") REFERENCES "centers"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_skill_slug_fkey" FOREIGN KEY ("skill_slug") REFERENCES "skills"("slug") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_prerequisite_id_fkey" FOREIGN KEY ("prerequisite_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "student_goals" ADD CONSTRAINT "student_goals_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "students"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "student_goals" ADD CONSTRAINT "student_goals_skill_slug_fkey" FOREIGN KEY ("skill_slug") REFERENCES "skills"("slug") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "students"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_course_id_fkey" FOREIGN KEY ("course_id") REFERENCES "courses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "learning_activity" ADD CONSTRAINT "learning_activity_student_id_course_id_fkey" FOREIGN KEY ("student_id", "course_id") REFERENCES "enrollments"("student_id", "course_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- Supabase-managed identities, business constraints and Data API privileges.
ALTER TABLE public.coaches ADD FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.students ADD FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;
ALTER TABLE public.courses ADD CHECK (total_lessons > 0);
ALTER TABLE public.course_prerequisites ADD CHECK (course_id <> prerequisite_id);
ALTER TABLE public.enrollments ADD CHECK (completed_lessons >= 0);

-- Supabase projects can grant Data API privileges to newly created public tables.
DO $$
BEGIN
  IF to_regclass('public._prisma_migrations') IS NOT NULL THEN
    REVOKE ALL ON public._prisma_migrations FROM public, anon, authenticated;
    ALTER TABLE public._prisma_migrations ENABLE ROW LEVEL SECURITY;
  END IF;
END;
$$;

-- A concurrent catalog edit and a progress write must agree on the denominator.
create function public.check_enrollment_progress() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  lesson_limit integer;
begin
  select total_lessons into lesson_limit from public.courses where id = new.course_id for share;
  if new.completed_lessons > lesson_limit then
    raise exception 'Completed lessons exceed the course total' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger check_enrollment_progress before insert or update of course_id, completed_lessons
on public.enrollments for each row execute function public.check_enrollment_progress();

create function public.check_course_total() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.enrollments
             where course_id = new.id and completed_lessons > new.total_lessons) then
    raise exception 'Course total would invalidate existing progress' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger check_course_total before update of total_lessons on public.courses
for each row when (new.total_lessons < old.total_lessons) execute function public.check_course_total();

-- Each child policy relies on students' own SELECT policy for center isolation.
alter table public.coaches enable row level security;
create policy read_own_assignment on public.coaches for select to authenticated
using (user_id = (select auth.uid()));

alter table public.students enable row level security;
create policy read_visible_students on public.students for select to authenticated
using (user_id = (select auth.uid()) or center_id in (select center_id from public.coaches));

alter table public.centers enable row level security;
create policy read_own_center on public.centers for select to authenticated
using (id in (select center_id from public.coaches)
       or id in (select center_id from public.students where user_id = (select auth.uid())));

alter table public.skills enable row level security;
alter table public.courses enable row level security;
alter table public.course_skills enable row level security;
alter table public.course_prerequisites enable row level security;
create policy read_skills on public.skills for select to authenticated using (true);
create policy read_courses on public.courses for select to authenticated using (true);
create policy read_course_skills on public.course_skills for select to authenticated using (true);
create policy read_prerequisites on public.course_prerequisites for select to authenticated using (true);

alter table public.student_goals enable row level security;
alter table public.enrollments enable row level security;
alter table public.learning_activity enable row level security;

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

-- Reused by the recommendation query and every authenticated enrollment insert.
create function public.prerequisites_met(p_student_id text, p_course_id text)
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
select distinct e.student_id, cs.skill_slug from public.enrollments e
join public.courses c on c.id = e.course_id
join public.course_skills cs on cs.course_id = e.course_id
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

-- Override hosted project defaults explicitly. Only identity columns can be supplied at enrollment.
revoke all on public.centers, public.coaches, public.students, public.skills, public.courses,
  public.course_skills, public.course_prerequisites, public.student_goals, public.enrollments,
  public.learning_activity, public.enrollment_status, public.earned_skills, public.student_activity_7d
  from public, anon, authenticated;
grant select on public.centers, public.coaches, public.students, public.skills, public.courses,
  public.course_skills, public.course_prerequisites, public.student_goals, public.enrollments,
  public.learning_activity, public.enrollment_status, public.earned_skills, public.student_activity_7d
  to authenticated;
grant insert (student_id, course_id) on public.enrollments to authenticated;
grant insert, delete on public.student_goals to authenticated;
revoke all on function public.prerequisites_met(text, text), public.check_course_total(),
  public.check_enrollment_progress() from public, anon, authenticated;
grant execute on function public.prerequisites_met(text, text) to authenticated;

commit;
