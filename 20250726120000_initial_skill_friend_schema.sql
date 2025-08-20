/*
          # [Initial Schema Setup for Skill Friend]
          This migration sets up the entire database schema for the Skill Friend application. It includes tables for users, courses, videos, challenges, payments, and progress tracking. It also establishes Row Level Security (RLS) policies to protect user data.

          ## Query Description: [This is a foundational migration and is safe to run on a new project. If you have existing tables with the same names, this will fail. It creates all necessary tables, relationships, and security rules for the application to function. No data will be lost as it only creates new structures.]
          
          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "High"
          - Requires-Backup: false
          - Reversible: false
          
          ## Structure Details:
          - Tables Created: user_profiles, courses, course_videos, mock_tests, user_video_progress, challenges, user_challenge_submissions, user_points, payments.
          - Views Created: leaderboard.
          - Functions/Triggers: handle_new_user, update_user_points_total.
          
          ## Security Implications:
          - RLS Status: Enabled on all user-data tables.
          - Policy Changes: Yes, new policies are created to ensure users can only access their own data.
          - Auth Requirements: Policies are based on the authenticated user's ID (auth.uid()).
          
          ## Performance Impact:
          - Indexes: Added on foreign keys and frequently queried columns for performance.
          - Triggers: One trigger on user_points to keep totals updated on user_profiles.
          - Estimated Impact: Low on a new database. The trigger is lightweight.
          */

-- 1. EXTENSIONS (if not already enabled)
create extension if not exists "uuid-ossp" with schema extensions;

-- 2. USER PROFILES TABLE
-- Stores public user data, linked to Supabase Auth.
create table public.user_profiles (
  id uuid not null primary key references auth.users on delete cascade,
  full_name text,
  plan_type text not null default 'free', -- 'free', 'pro'
  points integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.user_profiles is 'Public profile information for each user.';

-- 3. COURSES TABLE
create table public.courses (
  id uuid not null primary key default uuid_generate_v4(),
  title text not null,
  description text,
  thumbnail_url text,
  difficulty_level text, -- 'Beginner', 'Intermediate', 'Advanced'
  price_monthly numeric(10, 2),
  original_price numeric(10, 2),
  is_coming_soon boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.courses is 'Stores course information.';

-- 4. COURSE VIDEOS TABLE
create table public.course_videos (
  id uuid not null primary key default uuid_generate_v4(),
  course_id uuid not null references public.courses on delete cascade,
  title text not null,
  description text,
  video_url text not null,
  duration_seconds integer,
  order_index integer not null,
  points_reward integer not null default 10,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.course_videos is 'Individual videos for each course.';
create index on public.course_videos (course_id);

-- 5. MOCK TESTS TABLE
create table public.mock_tests (
    id uuid not null primary key default uuid_generate_v4(),
    course_id uuid not null references public.courses on delete cascade,
    title text not null,
    appears_after_video_order integer not null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.mock_tests is 'Mock tests within a course.';
create index on public.mock_tests (course_id);

-- 6. USER VIDEO PROGRESS TABLE
create table public.user_video_progress (
  id uuid not null primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users on delete cascade,
  video_id uuid not null references public.course_videos on delete cascade,
  course_id uuid not null references public.courses on delete cascade,
  progress_percentage numeric(5, 2) not null default 0.00,
  completed_at timestamp with time zone,
  unlocked_at timestamp with time zone not null default timezone('utc'::text, now()),
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.user_video_progress is 'Tracks user progress through videos.';
create index on public.user_video_progress (user_id, course_id);
create unique index on public.user_video_progress (user_id, video_id);

-- 7. CHALLENGES TABLE
create table public.challenges (
  id uuid not null primary key default uuid_generate_v4(),
  title text not null,
  description text,
  difficulty_level text not null, -- 'Easy', 'Medium', 'Hard'
  points_reward integer not null,
  icon_emoji text,
  problem_statement jsonb,
  test_cases jsonb,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.challenges is 'Coding challenges for users.';

-- 8. USER CHALLENGE SUBMISSIONS TABLE
create table public.user_challenge_submissions (
  id uuid not null primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users on delete cascade,
  challenge_id uuid not null references public.challenges on delete cascade,
  submitted_code text,
  is_successful boolean not null,
  points_earned integer not null default 0,
  submitted_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.user_challenge_submissions is 'Submissions for coding challenges.';
create index on public.user_challenge_submissions (user_id, challenge_id);

-- 9. USER POINTS LOG TABLE
create table public.user_points (
  id uuid not null primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users on delete cascade,
  points integer not null,
  source_type text not null, -- 'video', 'challenge'
  source_id uuid not null,
  description text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.user_points is 'Logs all points earned by a user.';
create index on public.user_points (user_id);

-- 10. PAYMENTS TABLE
create table public.payments (
  id uuid not null primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users on delete cascade,
  amount numeric(10, 2) not null,
  currency text not null default 'INR',
  status text not null, -- 'initiated', 'successful', 'failed'
  razorpay_payment_id text,
  razorpay_order_id text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.payments is 'Tracks user payments via Razorpay.';
create index on public.payments (user_id);

-- 11. LEADERBOARD VIEW
create or replace view public.leaderboard as
  select
    id,
    full_name,
    points,
    rank() over (order by points desc) as rank
  from
    public.user_profiles;
comment on view public.leaderboard is 'Dynamic leaderboard based on user points.';

-- 12. SETUP AUTH TRIGGERS
-- Function to create a user profile when a new user signs up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.user_profiles (id, full_name)
  values (new.id, new.raw_user_meta_data->>'full_name');
  return new;
end;
$$;

-- Trigger to call the function on new user creation
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Function to update total points on user_profiles
create or replace function public.update_user_points_total()
returns trigger
language plpgsql
as $$
begin
  update public.user_profiles
  set points = points + new.points
  where id = new.user_id;
  return new;
end;
$$;

-- Trigger to call the function when points are added
create trigger on_user_points_insert
  after insert on public.user_points
  for each row execute procedure public.update_user_points_total();

-- 13. ROW LEVEL SECURITY (RLS)
-- Enable RLS for all tables
alter table public.user_profiles enable row level security;
alter table public.courses enable row level security;
alter table public.course_videos enable row level security;
alter table public.mock_tests enable row level security;
alter table public.user_video_progress enable row level security;
alter table public.challenges enable row level security;
alter table public.user_challenge_submissions enable row level security;
alter table public.user_points enable row level security;
alter table public.payments enable row level security;

-- RLS Policies
-- Users can see all public courses, videos, and challenges
create policy "Allow public read access to courses" on public.courses for select using (true);
create policy "Allow public read access to videos" on public.course_videos for select using (true);
create policy "Allow public read access to mock tests" on public.mock_tests for select using (true);
create policy "Allow public read access to challenges" on public.challenges for select using (true);

-- Users can see all profiles, but can only update their own
create policy "Allow public read access to profiles" on public.user_profiles for select using (true);
create policy "Allow individual update access to profiles" on public.user_profiles for update using (auth.uid() = id);

-- Users can manage their own progress, submissions, points, and payments
create policy "Allow individual access to video progress" on public.user_video_progress for all using (auth.uid() = user_id);
create policy "Allow individual access to challenge submissions" on public.user_challenge_submissions for all using (auth.uid() = user_id);
create policy "Allow individual access to points log" on public.user_points for all using (auth.uid() = user_id);
create policy "Allow individual access to payments" on public.payments for all using (auth.uid() = user_id);

-- 14. SEED DATA (Optional, for demonstration)
-- Insert sample courses
insert into public.courses (title, description, thumbnail_url, difficulty_level, price_monthly, original_price)
values
  ('Complete Python Mastery', 'From zero to hero in Python 3. Learn fundamentals, data structures, OOP, and build real-world projects.', 'https://images.unsplash.com/photo-1555066931-4365d14bab8c?w=400', 'Beginner', 210, 499),
  ('Modern Web Development', 'Build responsive and dynamic websites with HTML, CSS, JavaScript, and modern frameworks. Includes 5 projects.', 'https://images.unsplash.com/photo-1542831371-29b0f74f9713?w=400', 'Intermediate', 210, 499),
  ('Java for Absolute Beginners', 'Understand the core concepts of Java and object-oriented programming. Perfect for first-time programmers.', 'https://images.unsplash.com/photo-1592997571659-0b21ff8483e3?w=400', 'Beginner', 210, 499);

-- Insert a "coming soon" course
insert into public.courses (title, description, thumbnail_url, is_coming_soon)
values
  ('Data Science with Python', 'Dive into data analysis, visualization, and machine learning with libraries like Pandas, NumPy, and Scikit-learn.', 'https://images.unsplash.com/photo-1579567761406-461487c3c188?w=400', true);

-- Insert sample challenges
insert into public.challenges (title, description, difficulty_level, points_reward, icon_emoji)
values
  ('Two Sum', 'Given an array of integers, return indices of the two numbers such that they add up to a specific target.', 'Easy', 100, '🔢'),
  ('FizzBuzz', 'Write a program that prints the numbers from 1 to 100. For multiples of three print "Fizz" instead of the number and for the multiples of five print "Buzz".', 'Easy', 100, '🎉'),
  ('Palindrome Checker', 'Check if a given string is a palindrome (reads the same forwards and backwards).', 'Medium', 150, '🔄');

</sql>
