-- LearnQuest initial schema for Supabase PostgreSQL
-- Run in Supabase SQL Editor. Supabase Auth owns user identities.
create extension if not exists pgcrypto;

create type public.app_role as enum ('teacher', 'student', 'admin');
create type public.quiz_status as enum ('draft', 'published', 'archived');
create type public.question_type as enum ('multiple_choice', 'multiple_select', 'true_false', 'short_answer', 'poll');
create type public.game_status as enum ('lobby', 'active', 'paused', 'completed', 'cancelled');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name varchar(100) not null default 'New user',
  role public.app_role not null default 'student',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)),
    'student'::public.app_role
  ) on conflict (id) do nothing;
  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create table public.classes (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  name varchar(140) not null,
  join_code varchar(12) unique,
  created_at timestamptz not null default now()
);
create table public.class_members (
  class_id uuid not null references public.classes(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (class_id, student_id)
);

create table public.quizzes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title varchar(160) not null,
  description text not null default '',
  status public.quiz_status not null default 'draft',
  time_limit_seconds integer check (time_limit_seconds is null or time_limit_seconds > 0),
  shuffle_questions boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.questions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  question_type public.question_type not null,
  prompt text not null,
  points numeric(8,2) not null default 1 check (points >= 0),
  explanation text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.question_options (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.questions(id) on delete cascade,
  option_text text not null,
  is_correct boolean not null default false,
  sort_order integer not null default 0
);
create table public.quiz_questions (
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  question_id uuid not null references public.questions(id) on delete cascade,
  sort_order integer not null default 0,
  points_override numeric(8,2) check (points_override is null or points_override >= 0),
  primary key (quiz_id, question_id)
);

create table public.quiz_versions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  version_number integer not null,
  snapshot jsonb not null,
  created_at timestamptz not null default now(),
  unique (quiz_id, version_number)
);

create table public.assignments (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  title varchar(160) not null,
  opens_at timestamptz,
  due_at timestamptz,
  max_attempts integer not null default 1 check (max_attempts > 0),
  created_at timestamptz not null default now()
);
create table public.assignment_classes (
  assignment_id uuid not null references public.assignments(id) on delete cascade,
  class_id uuid not null references public.classes(id) on delete cascade,
  primary key (assignment_id, class_id)
);

create table public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete restrict,
  host_id uuid not null references public.profiles(id) on delete cascade,
  pin char(6) not null unique,
  status public.game_status not null default 'lobby',
  current_question_index integer not null default -1,
  created_at timestamptz not null default now(),
  started_at timestamptz,
  ended_at timestamptz
);
create index game_sessions_pin_status_idx on public.game_sessions(pin, status);
create table public.game_participants (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.game_sessions(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  display_name varchar(50) not null,
  total_points numeric(10,2) not null default 0,
  joined_at timestamptz not null default now(),
  unique (session_id, user_id)
);
create index game_participants_session_idx on public.game_participants(session_id);

create table public.attempts (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete restrict,
  quiz_version_id uuid references public.quiz_versions(id) on delete set null,
  student_id uuid not null references public.profiles(id) on delete cascade,
  assignment_id uuid references public.assignments(id) on delete set null,
  game_session_id uuid references public.game_sessions(id) on delete set null,
  status varchar(20) not null default 'in_progress' check (status in ('in_progress','submitted','graded')),
  score numeric(10,2) not null default 0,
  max_score numeric(10,2) not null default 0,
  started_at timestamptz not null default now(),
  submitted_at timestamptz
);
create table public.attempt_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.attempts(id) on delete cascade,
  question_id uuid not null references public.questions(id) on delete restrict,
  answer jsonb not null default '{}'::jsonb,
  is_correct boolean,
  points_awarded numeric(10,2) not null default 0,
  answered_at timestamptz not null default now(),
  unique (attempt_id, question_id)
);

create table public.student_points (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  xp integer not null default 0 check (xp >= 0),
  updated_at timestamptz not null default now()
);
create table public.badges (
  id uuid primary key default gen_random_uuid(),
  code varchar(60) not null unique,
  name varchar(100) not null,
  description text not null default '',
  icon text
);
create table public.student_badges (
  student_id uuid not null references public.profiles(id) on delete cascade,
  badge_id uuid not null references public.badges(id) on delete cascade,
  awarded_at timestamptz not null default now(),
  primary key (student_id, badge_id)
);

-- Private Realtime channels use topic: game:<session UUID>.
-- SECURITY DEFINER helpers read membership without exposing game tables to browser roles.
create or replace function public.can_access_game_topic()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  topic_name text := realtime.topic();
  session_uuid uuid;
begin
  if topic_name !~ '^game:[0-9a-fA-F-]{36}$' then return false; end if;
  session_uuid := substring(topic_name from 6)::uuid;
  return exists (
    select 1 from public.game_sessions s
    where s.id = session_uuid
      and (s.host_id = (select auth.uid()) or exists (
        select 1 from public.game_participants p
        where p.session_id = s.id and p.user_id = (select auth.uid())
      ))
  );
end;
$$;

create or replace function public.can_publish_game_topic()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  topic_name text := realtime.topic();
  session_uuid uuid;
begin
  if topic_name !~ '^game:[0-9a-fA-F-]{36}$' then return false; end if;
  session_uuid := substring(topic_name from 6)::uuid;
  return exists (
    select 1 from public.game_sessions s
    where s.id = session_uuid and s.host_id = (select auth.uid())
  );
end;
$$;
grant execute on function public.can_access_game_topic() to authenticated;
grant execute on function public.can_publish_game_topic() to authenticated;

create policy "game members can receive room broadcasts"
on realtime.messages for select to authenticated
using (extension = 'broadcast' and public.can_access_game_topic());

create policy "game hosts can publish room broadcasts"
on realtime.messages for insert to authenticated
with check (extension = 'broadcast' and public.can_publish_game_topic());

-- Enable RLS on application tables. The PHP API uses a server-side DB connection
-- and enforces ownership/role checks in every endpoint. Direct browser table access
-- is intentionally not granted in this starter.
alter table public.profiles enable row level security;
alter table public.classes enable row level security;
alter table public.class_members enable row level security;
alter table public.quizzes enable row level security;
alter table public.questions enable row level security;
alter table public.question_options enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.quiz_versions enable row level security;
alter table public.assignments enable row level security;
alter table public.assignment_classes enable row level security;
alter table public.game_sessions enable row level security;
alter table public.game_participants enable row level security;
alter table public.attempts enable row level security;
alter table public.attempt_answers enable row level security;
alter table public.student_points enable row level security;
alter table public.badges enable row level security;
alter table public.student_badges enable row level security;

-- Remove default API table grants: the PHP API talks directly to Postgres;
-- Realtime policies above are evaluated using Supabase Auth JWTs.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
