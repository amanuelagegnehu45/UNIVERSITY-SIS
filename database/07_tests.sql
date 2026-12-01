-- 07_tests.sql
-- Tries to break the rules as real logged-in students. Needs 06_seed_test_data.sql first.
-- A red error starting with "TEST RESULTS:" is EXPECTED (it rolls everything back).

do $$
declare
  s1 uuid; s2 uuid; s3 uuid := gen_random_uuid();
  off_cs101 bigint; off_cs201 bigint;
  res text := '';
  n int;
begin
  select id into s1 from public.profiles where email = 'student1@test.local';
  select id into s2 from public.profiles where email = 'student2@test.local';
  select o.id into off_cs101 from public.course_offerings o join public.courses c on c.id = o.course_id where c.code = 'CS101';
  select o.id into off_cs201 from public.course_offerings o join public.courses c on c.id = o.course_id where c.code = 'CS201';

  insert into auth.users
    (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
     raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
     confirmation_token, recovery_token, email_change, email_change_token_new)
  values ('00000000-0000-0000-0000-000000000000', s3, 'authenticated', 'authenticated',
     'student3@test.local', crypt('Test@12345', gen_salt('bf')), now(),
     '{"provider":"email","providers":["email"]}', '{"full_name":"Student Three"}',
     now(), now(), '', '', '', '');
  insert into public.students (id, student_number, department_id, enrollment_year)
  select s3, 'STU003', department_id, 2025 from public.students where id = s1;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', s1::text, 'role', 'authenticated')::text, true);
    set local role authenticated;
    insert into public.enrollments (student_id, offering_id) values (s1, off_cs101);
    res := res || E'\n1 Duplicate registration: NOT BLOCKED (problem!)';
  exception when others then
    res := res || E'\n1 Duplicate registration: blocked -> ' || sqlerrm;
  end;
  reset role;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', s3::text, 'role', 'authenticated')::text, true);
    set local role authenticated;
    insert into public.enrollments (student_id, offering_id) values (s3, off_cs101);
    res := res || E'\n2 Full section: NOT BLOCKED (problem!)';
  exception when others then
    res := res || E'\n2 Full section: blocked -> ' || sqlerrm;
  end;
  reset role;

  update public.semesters set registration_open = false;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', s3::text, 'role', 'authenticated')::text, true);
    set local role authenticated;
    insert into public.enrollments (student_id, offering_id) values (s3, off_cs201);
    res := res || E'\n3 Closed registration: NOT BLOCKED (problem!)';
  exception when others then
    res := res || E'\n3 Closed registration: blocked -> ' || sqlerrm;
  end;
  reset role;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', s1::text, 'role', 'authenticated')::text, true);
    set local role authenticated;
    update public.profiles set role = 'admin' where id = s1;
    res := res || E'\n4 Self-promotion to admin: NOT BLOCKED (problem!)';
  exception when others then
    res := res || E'\n4 Self-promotion to admin: blocked -> ' || sqlerrm;
  end;
  reset role;

  perform set_config('request.jwt.claims', json_build_object('sub', s1::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.grades;
  res := res || E'\n5a Student One sees ' || n || ' grades (expected 2)';
  reset role;

  perform set_config('request.jwt.claims', json_build_object('sub', s2::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.grades;
  res := res || E'\n5b Student Two sees ' || n || ' grades (expected 0, unpublished)';
  reset role;

  perform set_config('request.jwt.claims', json_build_object('sub', s1::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  update public.grades set score = 100;
  get diagnostics n = row_count;
  res := res || E'\n6 Student edits grades: ' || n || ' rows changed (expected 0)';
  reset role;

  raise exception E'TEST RESULTS:%', res;
end $$;
