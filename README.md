# Upskill Dashboard

Upskill is an internal learning dashboard. A learner can see what they’ve earned, choose a skill to work toward, and enroll in one recommended course. A coach can open their center’s roster and see who needs a check-in and which course to discuss.

[Live dashboard](https://upskill-dashboard-zeta.vercel.app/) · [Loom walkthrough](https://www.loom.com/share/0f58c120fc9940ee82498f9c70aaf956)

[![Watch the 3-minute Upskill Dashboard walkthrough on Loom](.github/walkthrough.jpg)](https://www.loom.com/share/0f58c120fc9940ee82498f9c70aaf956)

## Account types

| Account type | Purpose | What they can do |
| --- | --- | --- |
| Learner | Work toward personal skill goals. | Set goals, enroll in a recommended course, complete lessons, and track progress and earned skills. |
| Coach | Decide who needs a check-in within their center. | Filter the roster by risk, open a student’s goals and course progress, and enroll them in the recommended course. |
| Admin | Manage access and learning content across centers. | Manage centers and rosters, link accounts, send or resend login emails, and maintain courses, lessons, and skills. |

**Two add-ons.** The coach roster highlights the unfinished course that has gone longest without activity for each student. The lesson reader lets learners mark individual lessons complete and undo a completion if they marked one by mistake.

## Data model and center access

React and Vite serve the UI. Supabase provides Auth and the PostgreSQL Data API. React sends requests with the signed-in user’s token. PostgreSQL enforces access, computes recommendations, and records progress. Prisma manages the database schema and versioned SQL migrations. Vercel serves the client, so there is no separate application server to deploy.

The tables below use their database names. Each key shown in parentheses is a composite primary key. [Prisma schema](backend/prisma/schema.prisma) · [SQL migrations, views, and access policies](backend/prisma/migrations)

| Table | Primary key | Relationships and purpose |
| --- | --- | --- |
| `centers` | `id` | One center has many students and coaches. |
| `students` | `id` | `center_id` is the current placement. Optional, unique `user_id` links to Supabase’s `auth.users.id`. A learner can have progress before receiving a login. |
| `coaches` | `user_id` | The primary key also references `auth.users.id`. Each coach belongs to one center through `center_id`. |
| `courses` | `id` | Shared course title and total number of lesson slots. |
| `skills` | `id` | Each skill has a unique slug. Goals and course outcomes reference the same vocabulary. |
| `course_skills` | `(course_id, skill_id)` | Many-to-many relationship between courses and the skills they teach. |
| `course_prerequisites` | `(course_id, prerequisite_id)` | Both keys reference courses. Each row identifies one required prior course. |
| `course_lessons` | `(course_id, position)` | One authored lesson per course position, with its title, duration, Markdown body, and revision. |
| `student_goals` | `(student_id, skill_id)` | One row per skill a learner wants to earn. |
| `enrollments` | `(student_id, course_id)` | One enrollment per learner and course, with its start time and completed lesson count. |
| `lesson_completions` | `(student_id, course_id, position)` | Credits a lesson position within an enrollment once. Completing or reopening a lesson updates this row and the enrollment count in one transaction. |
| `learning_activity` | `(student_id, course_id, occurred_at)` | Timestamped activity for an enrollment supplies the risk and active-day calculations. |
| `pending_assignments` | `id` | Reserves a unique normalized email for either a student record or a coaching center until account activation. |
| `login_contacts` | `id` | Stores a recipient’s name, unique email, and whether an admin has already requested a login email. |

**Shared across centers:** courses, lessons, skills, and prerequisites. **Scoped to a center:** the student roster and coach assignments. Row-level security restricts coaches to students currently in their center and learners to their own learning records. An admin can transfer a learner by updating `students.center_id` in the database. The learner’s UUID stays the same, so goals, enrollments, completions, and activity follow them. The previous center’s coaches lose access.

## Run locally

Use Node.js 24.12+ in the 24.x line, or 26+. Start with a fresh Supabase project and run each command block from the repository root.

### 1. Initialize the database

```sh
cd backend
npm ci
cp .env.example .env
```

Set `DIRECT_URL` in `backend/.env` to the project’s direct Postgres connection or its session-pooler connection on port 5432. For the demo admin, also set `SUPABASE_URL`, `SUPABASE_SECRET_KEY`, and a password of your choice in `UPSKILL_ADMIN_PASSWORD`. Keep these values server-side. The optional `DATABASE_URL` is for a server process using Prisma Client.

```sh
cd backend
npm run db:baseline
npm run db:deploy
npm run db:seed
npm run admin:create
```

Run the baseline once on a Supabase project with no existing Upskill tables. It acknowledges the existing Supabase platform schema. Deploy then creates the application tables, views, functions, and access policies. The final command provisions `admin@upskill.com` with an admin flag in server-managed Auth metadata.

### 2. Configure Auth and start the client

Enable Supabase’s Email provider and email confirmation. Under **Authentication → URL Configuration**, use `http://localhost:5173` as the development Site URL and allow both `http://localhost:5173/` and `http://localhost:5173/?setup=password` as redirects. The second URL handles password setup and recovery. Configure custom SMTP to deliver emails to recipients outside the Supabase project team. The hosted demo uses a one-hour email link expiry.

```sh
cd client
npm ci
cp .env.example .env.local
```

Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in `client/.env.local`, then start Vite:

```sh
cd client
npm run dev -- --port 5173 --strictPort
```

Sign in as the admin with the password you configured. Under **Students**, choose **Link account** on Aisha Rahman’s row and enter an email you control. Under **Coaches**, add a coach to **Main Center** using a second email you control.

For each new account, click **Email login link** on its row. Open the email in a separate browser profile or private window and follow the link to set a password. The learner sees Aisha’s existing progress, and the coach sees all three students in Main Center. Each can use their email and password for future sign-ins.

### 3. Check and deploy

From `client/`, run `npm run lint` and `npm run build`. On Vercel, select **Vite**, set the root directory to `client`, build with `npm run build`, and publish `dist`. Set the two `VITE_` variables before building. In Supabase, set the production Site URL to the deployed origin and allow the same two redirect paths. Apply future database releases separately with `npm run db:deploy` from `backend/`.

## AI assistance

I used OpenAI Codex to implement authentication and the three dashboards, draft the lesson articles, refine the mobile layouts, and check the implementation against the take-home brief. Codex also helped write this README.
