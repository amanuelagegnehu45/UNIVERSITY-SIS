-- 02_grading_and_services.sql
-- Grade scale, enrollments, grades, GPA views, timetable, announcements

create table grade_scale (
  letter       text primary key,
  grade_points numeric(3,2) not null,
  min_score    numeric(5,2) not null,
  max_score    numeric(5,2) not null,
  check (max_score >= min_score)
);

insert into grade_scale (letter, grade_points, min_score, max_score) values
  ('A+', 4.00, 90.00, 100.00),
  ('A',  4.00, 85.00,  89.99),
  ('A-', 3.75, 80.00,  84.99),
  ('B+', 3.50, 75.00,  79.99),
  ('B',  3.00, 70.00,  74.99),
  ('B-', 2.75, 65.00,  69.99),
  ('C+', 2.50, 60.00,  64.99),
  ('C',  2.00, 50.00,  59.99),
  ('D',  1.00, 40.00,  49.99),
  ('F',  0.00,  0.00,  39.99);

create table enrollments (
  id            bigint generated always as identity primary key,
  student_id    uuid   not null references students(id) on delete cascade,
  offering_id   bigint not null references course_offerings(id),
  status        text   not null default 'registered'
                check (status in ('registered', 'dropped')),
  registered_at timestamptz not null default now(),
  unique (student_id, offering_id)
);

create table grades (
  id            bigint generated always as identity primary key,
  enrollment_id bigint not null unique references enrollments(id) on delete cascade,
  score         numeric(5,2) check (score between 0 and 100),
  letter_grade  text references grade_scale(letter),
  published     boolean not null default false,
  graded_by     uuid references instructors(id),
  updated_at    timestamptz not null default now()
);

create or replace function set_letter_grade()
returns trigger
language plpgsql
as $$
begin
  if new.score is null then
    new.letter_grade := null;
  else
    select letter into new.letter_grade
    from grade_scale
    where new.score between min_score and max_score
    limit 1;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create trigger trg_set_letter_grade
before insert or update of score on grades
for each row execute function set_letter_grade();

create view student_gpa
with (security_invoker = true) as
select
  e.student_id,
  sum(c.credit_hours) as total_credits,
  round(sum(gs.grade_points * c.credit_hours)
        / nullif(sum(c.credit_hours), 0), 2) as gpa
from enrollments e
join grades g           on g.enrollment_id = e.id
join grade_scale gs     on gs.letter = g.letter_grade
join course_offerings o on o.id = e.offering_id
join courses c          on c.id = o.course_id
where e.status = 'registered' and g.published and g.letter_grade is not null
group by e.student_id;

create view student_semester_gpa
with (security_invoker = true) as
select
  e.student_id,
  o.semester_id,
  sum(c.credit_hours) as semester_credits,
  round(sum(gs.grade_points * c.credit_hours)
        / nullif(sum(c.credit_hours), 0), 2) as semester_gpa
from enrollments e
join grades g           on g.enrollment_id = e.id
join grade_scale gs     on gs.letter = g.letter_grade
join course_offerings o on o.id = e.offering_id
join courses c          on c.id = o.course_id
where e.status = 'registered' and g.published and g.letter_grade is not null
group by e.student_id, o.semester_id;

create table timetable_slots (
  id          bigint generated always as identity primary key,
  offering_id bigint   not null references course_offerings(id) on delete cascade,
  day_of_week smallint not null check (day_of_week between 1 and 7),  -- 1 = Monday
  start_time  time     not null,
  end_time    time     not null,
  room        text,
  check (end_time > start_time)
);

create table announcements (
  id          bigint generated always as identity primary key,
  title       text not null,
  body        text not null,
  target_role user_role,                    -- null = visible to everyone
  created_by  uuid not null references profiles(id),
  created_at  timestamptz not null default now()
);

create index idx_enrollments_student  on enrollments(student_id);
create index idx_enrollments_offering on enrollments(offering_id);
create index idx_grades_graded_by     on grades(graded_by);
create index idx_timetable_offering   on timetable_slots(offering_id);
create index idx_announcements_author on announcements(created_by);
