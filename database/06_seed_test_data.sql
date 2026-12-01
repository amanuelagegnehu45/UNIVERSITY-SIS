-- 06_seed_test_data.sql
-- DEVELOPMENT ONLY. Creates 3 test users (password: Test@12345). Delete before going live.
-- Run once.

do $$
declare
  v_dep   bigint;
  v_sem   bigint;
  v_cs101 bigint;
  v_cs201 bigint;
  v_cs301 bigint;
  v_off1  bigint;
  v_off2  bigint;
  v_off3  bigint;
  v_inst  uuid := gen_random_uuid();
  v_stu1  uuid := gen_random_uuid();
  v_stu2  uuid := gen_random_uuid();
  v_en1   bigint;
  v_en2   bigint;
  v_en3   bigint;
begin
  insert into auth.users
    (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
     raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
     confirmation_token, recovery_token, email_change, email_change_token_new)
  values
    ('00000000-0000-0000-0000-000000000000', v_inst, 'authenticated', 'authenticated',
     'instructor1@test.local', crypt('Test@12345', gen_salt('bf')), now(),
     '{"provider":"email","providers":["email"]}', '{"full_name":"Dr. Test Instructor"}',
     now(), now(), '', '', '', ''),
    ('00000000-0000-0000-0000-000000000000', v_stu1, 'authenticated', 'authenticated',
     'student1@test.local', crypt('Test@12345', gen_salt('bf')), now(),
     '{"provider":"email","providers":["email"]}', '{"full_name":"Student One"}',
     now(), now(), '', '', '', ''),
    ('00000000-0000-0000-0000-000000000000', v_stu2, 'authenticated', 'authenticated',
     'student2@test.local', crypt('Test@12345', gen_salt('bf')), now(),
     '{"provider":"email","providers":["email"]}', '{"full_name":"Student Two"}',
     now(), now(), '', '', '', '');

  update public.profiles set role = 'instructor' where id = v_inst;

  insert into public.departments (code, name)
  values ('CS', 'Computer Science') returning id into v_dep;

  insert into public.semesters (name, start_date, end_date, registration_open, is_current)
  values ('Fall 2026', '2026-09-01', '2027-01-15', true, true) returning id into v_sem;

  insert into public.students (id, student_number, department_id, enrollment_year) values
    (v_stu1, 'STU001', v_dep, 2025),
    (v_stu2, 'STU002', v_dep, 2025);

  insert into public.instructors (id, employee_number, department_id, title)
  values (v_inst, 'EMP001', v_dep, 'Dr.');

  insert into public.courses (code, title, credit_hours, department_id) values
    ('CS101', 'Introduction to Programming', 3, v_dep) returning id into v_cs101;
  insert into public.courses (code, title, credit_hours, department_id) values
    ('CS201', 'Data Structures', 3, v_dep) returning id into v_cs201;
  insert into public.courses (code, title, credit_hours, department_id) values
    ('CS301', 'Database Systems', 4, v_dep) returning id into v_cs301;

  insert into public.course_offerings (course_id, semester_id, instructor_id, section, capacity)
    values (v_cs101, v_sem, v_inst, 'A', 2)  returning id into v_off1;
  insert into public.course_offerings (course_id, semester_id, instructor_id, section, capacity)
    values (v_cs201, v_sem, v_inst, 'A', 30) returning id into v_off2;
  insert into public.course_offerings (course_id, semester_id, instructor_id, section, capacity)
    values (v_cs301, v_sem, v_inst, 'A', 30) returning id into v_off3;

  insert into public.timetable_slots (offering_id, day_of_week, start_time, end_time, room) values
    (v_off1, 1, '08:00', '09:30', 'Room 101'),
    (v_off1, 3, '08:00', '09:30', 'Room 101'),
    (v_off2, 2, '10:00', '11:30', 'Lab 2'),
    (v_off3, 4, '14:00', '16:00', 'Room 205');

  insert into public.enrollments (student_id, offering_id) values (v_stu1, v_off1) returning id into v_en1;
  insert into public.enrollments (student_id, offering_id) values (v_stu1, v_off2) returning id into v_en2;
  insert into public.enrollments (student_id, offering_id) values (v_stu2, v_off1) returning id into v_en3;

  insert into public.grades (enrollment_id, score, published, graded_by) values
    (v_en1, 92, true,  v_inst),
    (v_en2, 78, true,  v_inst),
    (v_en3, 55, false, v_inst);
end $$;
