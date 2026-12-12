# LearnQuest deployment guide (PHP API + Supabase + Vercel, no Docker)

## 1. Final architecture

```text
Browser
  ├── LearnQuest frontend (Bootstrap + JavaScript) ── Vercel static hosting
  ├── Supabase Auth (email/password) ──────────────── Supabase
  ├── Supabase Realtime (private Broadcast) ───────── Supabase
  └── HTTPS REST + Supabase access token
          └── PHP 8.2 REST API ─────────────────────── PHP-capable host
                  └── PDO_PGSQL + TLS ─────────────── Supabase PostgreSQL
```

No Docker and no PHP runtime on Vercel. Vercel serves the static frontend; PHP runs on a separate PHP host. The frontend URL and API URL may be different origins, so CORS must be configured exactly.

## 2. Supabase setup

1. Create a Supabase project and set a strong database password.
2. In **SQL Editor**, run `backend/database/schema.sql`.
3. In **Authentication → Providers**, enable Email. For production, keep email confirmation enabled.
4. In **Authentication → URL Configuration**, set the Site URL to the final Vercel URL, for example `https://learnquest.vercel.app`. Add the same URL to Redirect URLs.
5. In **Project Settings → API**, copy the Project URL and the publishable key (`sb_publishable_...`). The publishable key is intended for browser use; never put a secret/service-role key in the frontend.
6. In **Database → Connect**, choose the **Session pooler** connection string. Use the exact host and username shown by Supabase. Session mode is a suitable starting point for a PHP web host; if the PHP host supports IPv6 and is persistent, direct connection is also possible. Require TLS.
7. Confirm PHP host has outbound HTTPS to `YOUR_PROJECT_REF.supabase.co` and outbound PostgreSQL TLS to the pooler host.
8. In **Realtime → Settings**, disable public channel access after validating the private-channel policies in the schema. Private channels require the signed-in Supabase Auth JWT and RLS policies. Do not publish quiz answer keys in broadcast payloads.

The schema intentionally creates new accounts as `student`. To promote your own account to teacher, sign up first, then run this in the SQL Editor with your authenticated user UUID:

```sql
update public.profiles
set role = 'teacher'
where id = 'YOUR_AUTH_USER_UUID';
```

Do not allow users to select their own role during public signup.

## 3. PHP API host setup

Use a PHP hosting provider or VPS with:

- PHP 8.2 or later
- `pdo_pgsql` extension
- `curl` extension
- `mbstring` extension
- HTTPS certificate
- Apache rewrite support (or equivalent routing to `public/index.php`)

Upload the contents of `backend/`. Set the web document root to `backend/public` (recommended). Keep `.env` and `src/` outside the public document root. If your host cannot set a separate document root, deny direct access to all non-public directories at the web server level.

Set these environment variables in the hosting control panel. Do not commit real values:

```dotenv
APP_ENV=production
APP_DEBUG=false
APP_ORIGIN=https://learnquest.vercel.app
CORS_ORIGINS=https://learnquest.vercel.app
SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
DATABASE_URL=postgresql://postgres.PROJECT_REF:URL_ENCODED_PASSWORD@POOLER_HOST:5432/postgres?sslmode=require
```

`DATABASE_URL` must be copied from the Supabase Dashboard, not assembled by guessing the pooler hostname or username. URL-encode reserved characters in the password. The included PDO connection sets SSL mode to `require` and disables persistent connections. For stronger server identity verification, configure the Supabase root certificate and use `sslmode=verify-full` with the correct CA settings for your host.

After deployment, visit `https://YOUR_API_HOST/api/health`. It should return `{"ok":true,"service":"learnquest-api"}`. If it fails, check PHP error logs, `pdo_pgsql`, the pooler host, database password, and TLS.

## 4. Vercel frontend deployment

1. In `frontend/assets/js/config.js`, set:

```js
export const CONFIG = {
  SUPABASE_URL: 'https://YOUR_PROJECT_REF.supabase.co',
  SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_...',
  API_BASE_URL: 'https://YOUR_API_HOST/api'
};
```

2. Import the Git repository into Vercel and set **Root Directory** to `frontend`.
3. Framework Preset: **Other**.
4. Build Command: leave blank (no build step).
5. Output Directory: `.`.
6. Deploy. The Vercel URL is your initial domain, e.g. `https://learnquest.vercel.app` (the actual project slug is chosen in Vercel).
7. Update `APP_ORIGIN` and `CORS_ORIGINS` on the PHP host to the exact deployed origin, with no trailing slash.
8. Update Supabase Auth Site URL and Redirect URLs to the exact Vercel URL.

## 5. Authentication and security model

- Supabase Auth owns login, password reset, and access-token lifecycle.
- Browser sends `Authorization: Bearer <access_token>` to PHP.
- PHP validates the token by calling Supabase Auth `/auth/v1/user` using the publishable key. Do not trust user IDs sent in JSON.
- PHP uses a server-side PostgreSQL connection and checks ownership/role before writes.
- The database password is stored only on the PHP host. Publishable key may be in the frontend; secret/service-role keys must never be exposed.
- Public signups are students. Promote trusted teacher/admin accounts manually until a proper admin workflow exists.
- Realtime private channel topics use `game:<session UUID>`. SQL policies allow only session host/participants to receive broadcasts and only the host to publish.
- Broadcasts are not the source of truth. All game state, question delivery, answer submission, timer validation, and scoring must be checked by PHP/database. Never include correct answers in Realtime payloads.
- Add API rate limits, password reset UX, audit logs, stricter request validation, and monitoring before real student use.

## 6. Smoke test

1. Create a student account in the frontend.
2. Confirm the user appears in Supabase Auth and `public.profiles` with role `student`.
3. Promote your instructor account using the SQL statement above.
4. Sign in as teacher and call `GET /api/me`.
5. Create a quiz draft; verify it appears in `public.quizzes`.
6. Add question-builder endpoints before attempting a live session: current starter API expects a quiz to exist, but the UI for adding questions is not yet included.
7. Test private Realtime subscription using a host and participant account in a room. Verify a non-member cannot subscribe and a participant cannot publish host events.

## 7. Important current limitations

This package is a deployable foundation, not the complete Wayground-scale feature set. Included: Supabase authentication integration, PHP token validation, PostgreSQL schema, quiz draft creation/listing, game room creation/join/start API, and private Realtime authorization policies. Not yet implemented: full quiz/question builder, immutable quiz-version creation, question delivery, answer submission/grading, timer enforcement, assignments, class roster management UI, analytics, export, badges, and admin interface. Add those before using LearnQuest for graded assessments.
