-- 05_business_rules.sql
-- Registration rules enforced inside the database

create or replace function public.enforce_enrollment_rules()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  v_course_id   bigint;
  v_semester_id bigint;
  v_capacity    int;
  v_open        boolean;
  v_active      boolean;
  v_count       int;
begin
  -- Rule 1: an enrollment can never be moved to another student or offering
  if tg_op = 'UPDATE'
     and (new.student_id <> old.student_id or new.offering_id <> old.offering_id) then
    raise exception 'Cannot change the student or offering of an enrollment';
  end if;

  if new.status = 'registered'
     and (tg_op = 'INSERT' or old.status <> 'registered') then

    select o.course_id, o.semester_id, o.capacity, s.registration_open
      into v_course_id, v_semester_id, v_capacity, v_open
    from public.course_offerings o
    join public.semesters s on s.id = o.semester_id
    where o.id = new.offering_id;

    -- Rule 2: registration must be open (admins may override)
    if auth.uid() is not null and not public.is_admin() and not coalesce(v_open, false) then
      raise exception 'Registration is closed for this semester';
    end if;

    -- Rule 3: the student account must be active
    select is_active into v_active from public.profiles where id = new.student_id;
    if not coalesce(v_active, false) then
      raise exception 'This student account is not active';
    end if;

    -- Rule 4: no second section of the same course in the same semester
    if exists (
      select 1
      from public.enrollments e
      join public.course_offerings o2 on o2.id = e.offering_id
      where e.student_id = new.student_id
        and e.status = 'registered'
        and o2.course_id = v_course_id
        and o2.semester_id = v_semester_id
        and e.id is distinct from new.id
    ) then
      raise exception 'Already registered for this course in this semester';
    end if;

    -- Rule 5: the section must not be full
    if v_capacity is not null then
      select count(*) into v_count
      from public.enrollments
      where offering_id = new.offering_id
        and status = 'registered'
        and id is distinct from new.id;
      if v_count >= v_capacity then
        raise exception 'This course section is full';
      end if;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_enforce_enrollment_rules on public.enrollments;
create trigger trg_enforce_enrollment_rules
before insert or update on public.enrollments
for each row execute function public.enforce_enrollment_rules();
