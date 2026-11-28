-- Stable fixture UUIDs allow repeatable imports. New application rows get database-generated UUIDs.
DO $$
DECLARE
  main_center constant uuid := '11a54086-b765-417f-818b-e8de1cb2c394';
  aisha constant uuid := 'd5072e09-5962-45d7-9124-199fedfeacbb';
  rohan constant uuid := '5c660bdb-84c6-4275-b2b5-e470934f3ba5';
  priya constant uuid := 'fe89c039-2b01-430d-bb05-b20b634fc20e';
  web_foundations constant uuid := '1d89413c-dd8e-45ab-ae65-15579995d77d';
  javascript_essentials constant uuid := '384ee0b8-3c5f-430f-8b9f-16501b2e8a0c';
  react_basics constant uuid := '28c890ed-9746-4ea1-8c7e-846303fc113c';
  sql_fundamentals constant uuid := 'e63ce10d-cf9a-4bcd-8d17-62542aa335a1';
  building_dashboards constant uuid := 'f08811ff-d764-4b27-b036-78973978275a';
  user_research constant uuid := 'cc0aa619-28ba-4b7f-99e6-44fcb0c6e7e6';
BEGIN
  insert into public.centers (id, name) values
    (main_center, 'Main Center')
  on conflict do nothing;

  insert into public.students (id, name, center_id) values
    (aisha, 'Aisha Rahman', main_center),
    (rohan, 'Rohan Mehta', main_center),
    (priya, 'Priya Nair', main_center)
  on conflict do nothing;

  insert into public.skills (slug) values
    ('css'),
    ('dashboards'),
    ('data'),
    ('frontend'),
    ('html'),
    ('javascript'),
    ('product'),
    ('react'),
    ('sql'),
    ('user-research')
  on conflict do nothing;

  insert into public.courses (id, title, total_lessons) values
    (web_foundations, 'Web Foundations', 12),
    (javascript_essentials, 'JavaScript Essentials', 12),
    (react_basics, 'React Basics', 16),
    (sql_fundamentals, 'SQL Fundamentals', 10),
    (building_dashboards, 'Building Dashboards', 12),
    (user_research, 'User Research 101', 10)
  on conflict do nothing;

  insert into public.course_skills (course_id, skill_id)
  select pairs.course_id, skills.id
  from (values
    (web_foundations, 'html'),
    (web_foundations, 'css'),
    (web_foundations, 'frontend'),
    (javascript_essentials, 'javascript'),
    (javascript_essentials, 'frontend'),
    (react_basics, 'react'),
    (react_basics, 'frontend'),
    (sql_fundamentals, 'sql'),
    (sql_fundamentals, 'data'),
    (building_dashboards, 'dashboards'),
    (building_dashboards, 'sql'),
    (user_research, 'user-research'),
    (user_research, 'product')
  ) as pairs(course_id, slug)
  join public.skills on skills.slug = pairs.slug
  on conflict do nothing;

  insert into public.course_prerequisites (course_id, prerequisite_id) values
    (javascript_essentials, web_foundations),
    (react_basics, javascript_essentials),
    (building_dashboards, sql_fundamentals)
  on conflict do nothing;

  insert into public.student_goals (student_id, skill_id)
  select pairs.student_id, skills.id
  from (values
    (aisha, 'react'),
    (aisha, 'frontend'),
    (rohan, 'sql'),
    (rohan, 'dashboards'),
    (priya, 'product'),
    (priya, 'user-research')
  ) as pairs(student_id, slug)
  join public.skills on skills.slug = pairs.slug
  on conflict do nothing;

  insert into public.enrollments (student_id, course_id, enrolled_at, completed_lessons) values
    (aisha, web_foundations, '2026-08-12T09:00:00+05:30', 12),
    (aisha, javascript_essentials, '2026-08-28T09:00:00+05:30', 10),
    (aisha, react_basics, '2026-09-15T09:00:00+05:30', 4),
    (rohan, sql_fundamentals, '2026-07-20T10:00:00+05:30', 10),
    (rohan, building_dashboards, '2026-09-01T10:00:00+05:30', 3),
    (priya, user_research, '2026-09-10T11:00:00+05:30', 5)
  on conflict do nothing;

  insert into public.learning_activity (student_id, course_id, occurred_at) values
    (aisha, web_foundations, '2026-09-14T18:00:00+05:30'),
    (aisha, javascript_essentials, '2026-10-04T20:15:00+05:30'),
    (aisha, react_basics, '2026-10-05T12:00:00+05:30'),
    (rohan, sql_fundamentals, '2026-08-30T17:00:00+05:30'),
    (rohan, building_dashboards, '2026-09-28T16:40:00+05:30'),
    (priya, user_research, '2026-10-03T21:10:00+05:30')
  on conflict do nothing;
END;
$$;
