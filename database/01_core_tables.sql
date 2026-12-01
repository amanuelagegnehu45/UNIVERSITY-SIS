-- 01_core_tables.sql
-- Role type, departments, users, semesters, courses, offerings

create type user_role as enum ('student', 'instructor', 'admin');

create table departments (
  id          bigint generated always as identity primary key,
  code        text not null unique,
  name        text not null unique,
  created_at  timestamptz not null default now()
);

create table profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text not null,
  email       text not null unique,
  role        user_role not null default 'student',
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

create table students (
  id              uuid primary key references profiles(id) on delete cascade,
  student_number  text not null unique,
  department_id   bigint not null references departments(id),   -- one department per student
  enrollment_year int  not null,
  phone           text,
  date_of_birth   date
);

create table instructors (
  id              uuid primary key references profiles(id) on delete cascade,
  employee_number text not null unique,
  department_id   bigint not null references departments(id),
  title           text,
  phone           text
);

create table semesters (
  id                bigint generated always as identity primary key,
  name              text not null unique,
  start_date        date not null,
  end_date          date not null,
  registration_open boolean not null default false,
  is_current        boolean not null default false,
  constraint semesters_dates_valid check (end_date > start_date)
);
create unique index one_current_semester on semesters (is_current) where is_current;

create table courses (
  id            bigint generated always as identity primary key,
  code          text not null unique,
  title         text not null,
  credit_hours  numeric(3,1) not null check (credit_hours > 0),
  department_id bigint not null references departments(id),
  description   text
);

create table course_offerings (
  id            bigint generated always as identity primary key,
  course_id     bigint not null references courses(id),
  semester_id   bigint not null references semesters(id),
  instructor_id uuid references instructors(id),
  section       text not null default 'A',
  capacity      int check (capacity > 0),
  unique (course_id, semester_id, section)
);

create index idx_students_department    on students(department_id);
create index idx_instructors_department on instructors(department_id);
create index idx_courses_department     on courses(department_id);
create index idx_offerings_course       on course_offerings(course_id);
create index idx_offerings_semester     on course_offerings(semester_id);
create index idx_offerings_instructor   on course_offerings(instructor_id);
