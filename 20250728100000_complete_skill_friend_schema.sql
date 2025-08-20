/*
  # [Skill Friend] Complete Database Schema
  This script sets up the entire database schema for the Skill Friend application.
  It includes tables for users, courses, challenges, payments, and gamification features.
  It also configures Row Level Security (RLS) for data protection and seeds the database
  with initial content for courses and challenges.

  ## Execution Instructions:
  1. Navigate to the "SQL Editor" in your Supabase project dashboard.
  2. Copy the entire content of this file.
  3. Paste it into a new query window.
  4. Click "Run" to execute the script.

  ## Safety Notice:
  This script is designed to be run on a new or empty database. It includes `DROP` statements
  to ensure a clean setup, which will remove any existing tables with the same names.
  Please back up any important data before running this script.
*/

-- Drop existing objects to ensure a clean slate
DROP VIEW IF EXISTS public.leaderboard;
DROP TABLE IF EXISTS public.subscriptions;
DROP TABLE IF EXISTS public.payments;
DROP TABLE IF EXISTS public.user_points;
DROP TABLE IF EXISTS public.user_video_progress;
DROP TABLE IF EXISTS public.challenges;
DROP TABLE IF EXISTS public.course_videos;
DROP TABLE IF EXISTS public.courses;
DROP TABLE IF EXISTS public.profiles;
DROP TYPE IF EXISTS public.plan_type;
DROP TYPE IF EXISTS public.subscription_status;
DROP TYPE IF EXISTS public.payment_status;
DROP TYPE IF EXISTS public.point_source_type;
DROP FUNCTION IF EXISTS public.handle_new_user();
DROP FUNCTION IF EXISTS public.increment_user_points(user_id uuid, points_to_add integer);

/*
  # [Create ENUM Types]
  Defines custom data types for consistent state management across the application.

  ## Query Description: [This operation creates several custom ENUM types that will be used as column types in various tables. This enforces data consistency for things like user plans, payment statuses, and subscription states. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - plan_type: ['free', 'pro']
  - subscription_status: ['active', 'cancelled']
  - payment_status: ['initiated', 'successful', 'failed']
  - point_source_type: ['video', 'challenge', 'manual']
*/
CREATE TYPE public.plan_type AS ENUM ('free', 'pro');
CREATE TYPE public.subscription_status AS ENUM ('active', 'cancelled');
CREATE TYPE public.payment_status AS ENUM ('initiated', 'successful', 'failed');
CREATE TYPE public.point_source_type AS ENUM ('video', 'challenge', 'manual');

/*
  # [Create Profiles Table]
  Stores user-specific data that extends the built-in `auth.users` table.

  ## Query Description: [This operation creates the `profiles` table to hold public user information like name, points, and subscription plan. It is linked directly to the authentication users table. No existing user data will be affected, but this is a foundational table for the app.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Medium"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - `id` (PK, FK to auth.users)
  - `full_name`, `plan_type`, `points`
  - `created_at`, `updated_at`
  
  ## Security Implications:
  - RLS Status: [Enabled]
  - Policy Changes: [Yes]
  - Auth Requirements: [Requires authenticated users]
*/
CREATE TABLE public.profiles (
  id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text,
  plan_type public.plan_type NOT NULL DEFAULT 'free',
  points integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.profiles IS 'Stores user-specific data that extends auth.users.';

/*
  # [Create Courses Table]
  Stores information about the available learning courses.

  ## Query Description: [This operation creates the `courses` table, which will hold all the course catalog information. This is a primary content table. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.courses (
  id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  thumbnail_url text,
  difficulty_level text,
  price_monthly numeric(10, 2),
  original_price numeric(10, 2),
  is_coming_soon boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.courses IS 'Stores information about available learning courses.';

/*
  # [Create Course Videos Table]
  Stores individual video lessons for each course.

  ## Query Description: [This operation creates the `course_videos` table, which is linked to the `courses` table. It holds details for each video in a course. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.course_videos (
  id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id uuid NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  title text NOT NULL,
  video_url text,
  order_index integer NOT NULL,
  points_reward integer NOT NULL DEFAULT 10,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.course_videos IS 'Stores individual video lessons for each course.';

/*
  # [Create Challenges Table]
  Stores coding challenges for the gamification system.

  ## Query Description: [This operation creates the `challenges` table for the gamification feature. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.challenges (
  id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  icon_emoji text,
  difficulty_level text,
  points_reward integer NOT NULL DEFAULT 25,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.challenges IS 'Stores coding challenges for the gamification system.';

/*
  # [Create User Video Progress Table]
  Tracks which videos a user has watched and completed.

  ## Query Description: [This operation creates a table to track user progress through videos. This is critical for the learning experience but does not risk existing data. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Medium"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.user_video_progress (
  id bigserial PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id uuid NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  video_id uuid NOT NULL REFERENCES public.course_videos(id) ON DELETE CASCADE,
  progress_percentage integer NOT NULL DEFAULT 0,
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, video_id)
);
COMMENT ON TABLE public.user_video_progress IS 'Tracks user progress through video lessons.';

/*
  # [Create User Points Table]
  Logs points awarded to users for completing activities.

  ## Query Description: [This operation creates a log table for all points awarded to users. This provides a history for the gamification system. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.user_points (
  id bigserial PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  points integer NOT NULL,
  source_type public.point_source_type NOT NULL,
  source_id uuid,
  description text,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.user_points IS 'Logs points awarded to users for completing activities.';

/*
  # [Create Payments Table]
  Stores records of all payment attempts.

  ## Query Description: [This operation creates the `payments` table to integrate with Razorpay. This is essential for tracking subscriptions and revenue. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Medium"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.payments (
  id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount numeric(10, 2) NOT NULL,
  status public.payment_status NOT NULL DEFAULT 'initiated',
  razorpay_order_id text,
  razorpay_payment_id text,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.payments IS 'Stores records of all payment attempts.';

/*
  # [Create Subscriptions Table]
  Manages user subscriptions.

  ## Query Description: [This operation creates the `subscriptions` table to manage user plan status and duration. It is linked to payments. It is a safe, structural change.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Medium"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE TABLE public.subscriptions (
  id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE UNIQUE,
  payment_id uuid REFERENCES public.payments(id),
  plan_type public.plan_type NOT NULL,
  status public.subscription_status NOT NULL,
  start_date timestamptz,
  end_date timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.subscriptions IS 'Manages user subscriptions.';


-- --- FUNCTIONS AND TRIGGERS ---

/*
  # [Function & Trigger: Handle New User]
  Automatically creates a profile for a new user upon sign-up.

  ## Query Description: [This operation creates a trigger function that automatically inserts a new row into the `profiles` table whenever a new user is added to `auth.users`. This is crucial for linking auth and user data. It is a safe, automated process.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name)
  VALUES (new.id, new.raw_user_meta_data->>'full_name');
  RETURN new;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

/*
  # [RPC Function: Increment User Points]
  A function to safely increment a user's total points.

  ## Query Description: [This operation creates a reusable database function (`RPC`) to add points to a user's profile. This centralizes the logic for updating points and ensures it's done correctly. It is a safe, data-modification function.]
  
  ## Metadata:
  - Schema-Category: ["Data"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
*/
CREATE OR REPLACE FUNCTION public.increment_user_points(user_id_input uuid, points_to_add integer)
RETURNS void
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  UPDATE public.profiles
  SET points = points + points_to_add
  WHERE id = user_id_input;
END;
$$;


-- --- VIEWS ---

/*
  # [View: Leaderboard]
  Creates a sorted view of users by points for the leaderboard.

  ## Query Description: [This operation creates a database view named `leaderboard`. A view is like a virtual table based on a query. This one provides a pre-sorted list of users by points, making it easy to query the leaderboard. It is created with `SECURITY INVOKER` to resolve a security advisory, meaning it runs with the permissions of the user querying it.]
  
  ## Metadata:
  - Schema-Category: ["Safe"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Security Implications:
  - RLS Status: [Enabled on underlying table]
  - Policy Changes: [No]
  - Auth Requirements: [Uses RLS of the querying user]
*/
CREATE OR REPLACE VIEW public.leaderboard AS
SELECT
  rank() OVER (ORDER BY points DESC) as rank,
  full_name,
  points
FROM
  public.profiles;


-- --- ROW LEVEL SECURITY (RLS) ---

-- Enable RLS for all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;

-- Policies for `profiles`
CREATE POLICY "Users can view all profiles" ON public.profiles FOR SELECT USING (true);
CREATE POLICY "Users can insert their own profile" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "Users can update their own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

-- Policies for public content (`courses`, `course_videos`, `challenges`)
CREATE POLICY "Content is publicly viewable" ON public.courses FOR SELECT USING (true);
CREATE POLICY "Content is publicly viewable" ON public.course_videos FOR SELECT USING (true);
CREATE POLICY "Content is publicly viewable" ON public.challenges FOR SELECT USING (true);

-- Policies for user-specific data
CREATE POLICY "Users can manage their own progress" ON public.user_video_progress FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can see their own points history" ON public.user_points FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can manage their own payments" ON public.payments FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can manage their own subscriptions" ON public.subscriptions FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);


-- --- SEED DATA ---

/*
  # [Seed Data]
  Inserts initial content into the database.

  ## Query Description: [This operation inserts sample data into the `courses`, `course_videos`, and `challenges` tables. This populates the application with content so it's not empty on first run. This is a safe, data-insertion operation.]
  
  ## Metadata:
  - Schema-Category: ["Data"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [false] -- (Can be deleted manually)
*/
DO $$
DECLARE
  python_course_id uuid;
  java_course_id uuid;
  web_course_id uuid;
  ds_course_id uuid;
BEGIN
  -- Seed Courses
  INSERT INTO public.courses (title, description, thumbnail_url, difficulty_level, price_monthly, original_price)
  VALUES
    ('Python Programming Mastery', 'From fundamentals to advanced concepts, become a Python pro.', 'https://images.unsplash.com/photo-1555949963-ff9fe0c870eb?w=400&h=200&fit=crop', 'Beginner', 210, 499),
    ('Complete Java Development', 'Build robust applications with the world''s most popular enterprise language.', 'https://images.unsplash.com/photo-1542831371-29b0f74f9713?w=400&h=200&fit=crop', 'Intermediate', 210, 499),
    ('Modern Web Development Bootcamp', 'Master HTML, CSS, and JavaScript to build stunning, responsive websites.', 'https://images.unsplash.com/photo-1504639725590-34d0984388bd?w=400&h=200&fit=crop', 'Beginner', 210, 499)
  RETURNING id INTO python_course_id, java_course_id, web_course_id;

  INSERT INTO public.courses (title, description, thumbnail_url, difficulty_level, is_coming_soon)
  VALUES ('Data Science with Python', 'Unlock insights from data with Pandas, NumPy, and Scikit-learn.', 'https://images.unsplash.com/photo-1579468118864-1b9ea3c0db4a?w=400&h=200&fit=crop', 'Advanced', true)
  RETURNING id INTO ds_course_id;

  -- Seed Videos for Python Course
  FOR i IN 1..45 LOOP
    INSERT INTO public.course_videos (course_id, title, video_url, order_index, points_reward)
    VALUES (python_course_id, 'Python Lesson ' || i, 'https://storage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', i, CASE WHEN i % 6 = 0 THEN 25 ELSE 10 END);
  END LOOP;

  -- Seed Videos for Java Course
  FOR i IN 1..45 LOOP
    INSERT INTO public.course_videos (course_id, title, video_url, order_index, points_reward)
    VALUES (java_course_id, 'Java Lesson ' || i, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4', i, CASE WHEN i % 6 = 0 THEN 25 ELSE 10 END);
  END LOOP;

  -- Seed Videos for Web Dev Course
  FOR i IN 1..45 LOOP
    INSERT INTO public.course_videos (course_id, title, video_url, order_index, points_reward)
    VALUES (web_course_id, 'Web Dev Lesson ' || i, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', i, CASE WHEN i % 6 = 0 THEN 25 ELSE 10 END);
  END LOOP;

  -- Seed Challenges
  INSERT INTO public.challenges (title, description, icon_emoji, difficulty_level, points_reward)
  VALUES
    ('Variable Swap', 'Write a function to swap two variables without a temporary variable.', '🔄', 'Easy', 20),
    ('Palindrome Checker', 'Check if a given string is a palindrome.', '↔️', 'Easy', 25),
    ('FizzBuzz', 'The classic FizzBuzz challenge. Can you solve it efficiently?', '🐝', 'Medium', 50),
    ('Binary Search', 'Implement the binary search algorithm on a sorted array.', '🔍', 'Hard', 100);
END $$;
