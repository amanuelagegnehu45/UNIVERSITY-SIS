# University SIS: Database

PostgreSQL on Supabase. Run the files **in order** in the Supabase SQL Editor
(choose "Run and enable RLS" if asked).

| File | Purpose |
|---|---|
| `01_core_tables.sql` | Role type, departments, profiles, students, instructors, semesters, courses, offerings |
| `02_grading_and_services.sql` | Grade scale, enrollments, grades, GPA views, timetable, announcements |
| `03_auth.sql` | Auto-create profile on signup, role helper |
| `04_permissions_and_rls.sql` | Table permissions, RLS, access policies |
| `05_business_rules.sql` | Registration rules (duplicates, capacity, open/closed, active) |
| `06_seed_test_data.sql` | **Dev only**: test users and sample data (password `Test@12345`) |
| `07_tests.sql` | Rule-breaking tests (the `TEST RESULTS:` error is expected) |

## First admin
Create a user in Supabase **Authentication > Users**, then run:
`update profiles set role = 'admin' where email = 'your-email@example.com';`

## Security notes
- The frontend uses the project URL and the **anon** key only.
- Never put the **service_role** key in frontend code or on GitHub.
- Delete the `@test.local` users before going live.

## ERD
```mermaid
erDiagram
  departments ||--o{ students : "has"
  departments ||--o{ instructors : "has"
  departments ||--o{ courses : "offers"
  profiles ||--o| students : "is a"
  profiles ||--o| instructors : "is a"
  profiles ||--o{ announcements : "posts"
  courses ||--o{ course_offerings : "taught as"
  semesters ||--o{ course_offerings : "contains"
  instructors ||--o{ course_offerings : "teaches"
  course_offerings ||--o{ enrollments : "has"
  course_offerings ||--o{ timetable_slots : "scheduled in"
  students ||--o{ enrollments : "registers"
  enrollments ||--o| grades : "receives"
  grade_scale ||--o{ grades : "gives letter"
  instructors ||--o{ grades : "enters"
```
