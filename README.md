# LearnQuest — PHP + Supabase + Vercel (no Docker)

This starter separates the static web client from the PHP API:

- **Frontend:** Bootstrap 5 + vanilla JavaScript, deployed to Vercel as a static site (`frontend/`).
- **Backend:** PHP 8.2+ REST API on a PHP-capable host (`backend/`). It is NOT deployed as a Vercel PHP Function.
- **Database:** Supabase PostgreSQL, accessed only by the PHP API using PDO_PGSQL over TLS.
- **Authentication:** Supabase Auth (email/password). The browser receives a Supabase access token; PHP validates it by calling Supabase Auth `/auth/v1/user`.
- **Live game events:** Supabase Realtime private Broadcast channels. Database RLS restricts channel membership.
- **Uploads:** Supabase Storage (signed uploads/downloads should be added through server endpoints before enabling student uploads).

## Why two deployments?
Vercel's supported PHP deployment path uses a container. This project intentionally does not use Docker. Therefore, Vercel serves the frontend while the PHP API runs on a PHP host such as shared hosting or a PHP VPS. The API host must provide PHP 8.2+, `pdo_pgsql`, HTTPS, and outbound HTTPS access to Supabase.

## Repository layout

```text
learnquest/
├── backend/
│   ├── public/index.php
│   ├── public/.htaccess
│   ├── src/{bootstrap.php,Database.php,Http.php,Auth.php,QuizController.php,GameController.php}
│   ├── database/schema.sql
│   └── .env.example
├── frontend/
│   ├── index.html
│   ├── vercel.json
│   └── assets/{css/app.css,js/config.js,js/supabase.js,js/api.js,js/app.js}
├── docs/DEPLOYMENT.md
└── README.md
```

## Quick start

1. Create a Supabase project and run `backend/database/schema.sql` in its SQL Editor.
2. Enable Email provider in Supabase Auth. Set the site URL to your Vercel URL and add that URL to allowed redirect URLs.
3. Copy `backend/.env.example` to `.env` on your PHP host (outside the public web root). Fill in the Supabase URL, publishable key, and Postgres pooler connection details.
4. Deploy `backend/public` as the web root on your PHP host. Configure its environment variables and HTTPS.
5. Copy `frontend/assets/js/config.example.js` to `config.js` (or edit `config.js`) with the public Supabase URL, publishable key, and PHP API URL.
6. Import `frontend/` as a separate Vercel project. Framework preset: **Other**; build command: blank; output directory: `.`.
7. Add the deployed Vercel URL to Supabase Auth URL configuration and to `APP_ORIGIN` on the PHP host.

See `docs/DEPLOYMENT.md` for the complete checklist.

## Included API endpoints

- `GET /api/health`
- `GET /api/me` (Supabase access token required)
- `GET /api/quizzes`
- `POST /api/quizzes`
- `POST /api/games` (teacher creates a live room)
- `POST /api/games/join` (student joins by PIN)
- `POST /api/games/{id}/start`

This is an implementation starter, not a finished commercial-grade platform. Question authoring UI, assignment engine, grading variations, reporting, rate limiting, email workflows, and full admin screens remain planned modules. Do not expose service-role or database credentials in frontend code.
