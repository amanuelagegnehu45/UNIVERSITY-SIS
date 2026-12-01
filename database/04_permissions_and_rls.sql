-- 04_permissions_and_rls.sql
-- Table permissions, Row Level Security, and policies

-- Permissions: logged-in users only (RLS limits the rows)
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage, select on sequences to authenticated;

-- Turn on RLS everywhere
alter table departments      enable row level security;
alter table profiles         enable row level security;
alter table students         enable row level security;
alter table instructors      enable row level security;
alter table semesters        enable row level security;
alter table courses          enable row level security;
alter table course_offerings enable row level security;
alter table grade_scale      enable row level security;
alter table enrollments      enable row level security;
alter table grades           enable row level security;
alter table timetable_slots  enable row level security;
alter table announcements    enable row level security;

-- Clear old policies so this file can be re-run
do $$
declare r record;
begin
  for r in select schemaname, tablename, policyname
           from pg_policies where schemaname = 'public'
  loop
    execute format('drop policy %I on %I.%I', r.policyname, r.schemaname, r.tablename);
  end loop;
end $$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer set search_path = ''
as $$
  select coalesce((select role = 'admin' from public.profiles where id = auth.uid()), false);
$$;

-- Only admins may change role / is_active
create or replace function public.protect_profile_columns()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  if auth.uid() is not null
     and not public.is_admin()
     and (new.role is distinct from old.role
          or new.is_active is distinct from old.is_active) then
    raise exception 'Only admins can change role or active status';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile on public.profiles;
create trigger trg_protect_profile
before update on public.profiles
for each row execute function public.protect_profile_columns();

-- Catalog tables: everyone logged in reads, admin writes
do $$
declare t text;
begin
  foreach t in array array['departments','semesters','courses','course_offerings',
                           'timetable_slots','grade_scale','instructors']
  loop
    execute format('create policy "read %1$s" on public.%1$I for select to authenticated using (true)', t);
    execute format('create policy "admin manage %1$s" on public.%1$I for all to authenticated
                    using (public.is_admin()) with check (public.is_admin())', t);
  end loop;
end $$;

-- PROFILES
create policy "profiles read" on public.profiles
for select to authenticated
using (
  id = auth.uid()
  or public.is_admin()
  or role = 'instructor'
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.student_id = profiles.id and o.instructor_id = auth.uid()
  )
);
create policy "profiles update" on public.profiles
for update to authenticated
using (id = auth.uid() or public.is_admin())
with check (id = auth.uid() or public.is_admin());
create policy "profiles admin insert" on public.profiles
for insert to authenticated with check (public.is_admin());
create policy "profiles admin delete" on public.profiles
for delete to authenticated using (public.is_admin());

-- STUDENTS
create policy "students read" on public.students
for select to authenticated
using (
  id = auth.uid()
  or public.is_admin()
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.student_id = students.id and o.instructor_id = auth.uid()
  )
);
create policy "students admin manage" on public.students
for all to authenticated
using (public.is_admin()) with check (public.is_admin());

-- ENROLLMENTS
create policy "enrollments read" on public.enrollments
for select to authenticated
using (
  student_id = auth.uid()
  or public.is_admin()
  or exists (
    select 1 from public.course_offerings o
    where o.id = enrollments.offering_id and o.instructor_id = auth.uid()
  )
);
create policy "enrollments insert" on public.enrollments
for insert to authenticated
with check (
  (student_id = auth.uid() and public.get_my_role() = 'student')
  or public.is_admin()
);
create policy "enrollments update" on public.enrollments
for update to authenticated
using (student_id = auth.uid() or public.is_admin())
with check (student_id = auth.uid() or public.is_admin());
create policy "enrollments admin delete" on public.enrollments
for delete to authenticated using (public.is_admin());

-- GRADES
create policy "grades read" on public.grades
for select to authenticated
using (
  public.is_admin()
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.id = grades.enrollment_id
      and (o.instructor_id = auth.uid()
           or (e.student_id = auth.uid() and grades.published))
  )
);
create policy "grades instructor insert" on public.grades
for insert to authenticated
with check (
  public.is_admin()
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.id = grades.enrollment_id and o.instructor_id = auth.uid()
  )
);
create policy "grades instructor update" on public.grades
for update to authenticated
using (
  public.is_admin()
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.id = grades.enrollment_id and o.instructor_id = auth.uid()
  )
)
with check (
  public.is_admin()
  or exists (
    select 1 from public.enrollments e
    join public.course_offerings o on o.id = e.offering_id
    where e.id = grades.enrollment_id and o.instructor_id = auth.uid()
  )
);
create policy "grades admin delete" on public.grades
for delete to authenticated using (public.is_admin());

-- ANNOUNCEMENTS
create policy "announcements read" on public.announcements
for select to authenticated
using (
  public.is_admin()
  or target_role is null
  or target_role = public.get_my_role()
);
create policy "announcements admin manage" on public.announcements
for all to authenticated
using (public.is_admin())
with check (public.is_admin() and created_by = auth.uid());
