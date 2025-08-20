/*
# Complete Skill Friend Database Schema Fix

This migration creates a complete, fresh schema for the Skill Friend platform, handling any existing conflicts and ensuring proper functionality.

## Query Description:
This operation will create a comprehensive database schema for the Skill Friend learning platform. It safely handles existing tables and views, ensures proper relationships, and sets up authentication triggers. This is designed to resolve schema conflicts and establish a stable foundation.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "High"
- Requires-Backup: true
- Reversible: false

## Structure Details:
- profiles table linked to auth.users
- courses table with video metadata
- course_videos table with learning content
- challenges table for coding challenges
- user_video_progress for tracking learning
- user_points for gamification
- payments for subscription handling
- leaderboard view for rankings

## Security Implications:
- RLS Status: Enabled on all tables
- Policy Changes: Yes - comprehensive RLS policies
- Auth Requirements: Integration with Supabase Auth

## Performance Impact:
- Indexes: Added on foreign keys and frequently queried columns
- Triggers: Added for profile creation and leaderboard updates
- Estimated Impact: Improved query performance with proper indexing
*/

-- Drop existing problematic views first
DROP VIEW IF EXISTS leaderboard CASCADE;

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create profiles table (linked to auth.users)
CREATE TABLE IF NOT EXISTS profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    full_name TEXT,
    email TEXT,
    plan_type TEXT DEFAULT 'free' CHECK (plan_type IN ('free', 'pro', 'enterprise')),
    points INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Create courses table
CREATE TABLE IF NOT EXISTS courses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    thumbnail_url TEXT,
    difficulty_level TEXT DEFAULT 'Beginner' CHECK (difficulty_level IN ('Beginner', 'Intermediate', 'Advanced')),
    price_monthly DECIMAL(10,2) DEFAULT 210.00,
    original_price DECIMAL(10,2) DEFAULT 500.00,
    is_coming_soon BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Create course_videos table
CREATE TABLE IF NOT EXISTS course_videos (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE NOT NULL,
    title TEXT NOT NULL,
    description TEXT,
    video_url TEXT NOT NULL,
    order_index INTEGER NOT NULL,
    duration_minutes INTEGER DEFAULT 0,
    points_reward INTEGER DEFAULT 10,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(course_id, order_index)
);

-- Create challenges table
CREATE TABLE IF NOT EXISTS challenges (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    difficulty_level TEXT DEFAULT 'Easy' CHECK (difficulty_level IN ('Easy', 'Medium', 'Hard')),
    points_reward INTEGER DEFAULT 50,
    icon_emoji TEXT DEFAULT '💻',
    problem_statement TEXT,
    starter_code TEXT,
    solution_code TEXT,
    test_cases JSONB DEFAULT '[]',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Create user_video_progress table
CREATE TABLE IF NOT EXISTS user_video_progress (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    video_id UUID REFERENCES course_videos(id) ON DELETE CASCADE NOT NULL,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE NOT NULL,
    progress_percentage DECIMAL(5,2) DEFAULT 0,
    completed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(user_id, video_id)
);

-- Create user_points table
CREATE TABLE IF NOT EXISTS user_points (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    points INTEGER NOT NULL,
    source_type TEXT NOT NULL CHECK (source_type IN ('video', 'challenge', 'bonus', 'referral')),
    source_id UUID,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Create payments table
CREATE TABLE IF NOT EXISTS payments (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    currency TEXT DEFAULT 'INR',
    status TEXT DEFAULT 'initiated' CHECK (status IN ('initiated', 'successful', 'failed', 'cancelled')),
    razorpay_order_id TEXT,
    razorpay_payment_id TEXT,
    razorpay_signature TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Create updated_at trigger function
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = timezone('utc'::text, now());
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Add updated_at triggers
DROP TRIGGER IF EXISTS update_profiles_updated_at ON profiles;
CREATE TRIGGER update_profiles_updated_at
    BEFORE UPDATE ON profiles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_user_video_progress_updated_at ON user_video_progress;
CREATE TRIGGER update_user_video_progress_updated_at
    BEFORE UPDATE ON user_video_progress
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_payments_updated_at ON payments;
CREATE TRIGGER update_payments_updated_at
    BEFORE UPDATE ON payments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Create profile creation trigger
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id, full_name, email)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
        NEW.email
    );
    RETURN NEW;
END;
$$;

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Create the trigger
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Create function to update user points
CREATE OR REPLACE FUNCTION update_user_total_points()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    UPDATE profiles 
    SET points = (
        SELECT COALESCE(SUM(points), 0) 
        FROM user_points 
        WHERE user_id = NEW.user_id
    )
    WHERE id = NEW.user_id;
    RETURN NEW;
END;
$$;

-- Create trigger for points update
DROP TRIGGER IF EXISTS update_total_points ON user_points;
CREATE TRIGGER update_total_points
    AFTER INSERT ON user_points
    FOR EACH ROW EXECUTE FUNCTION update_user_total_points();

-- Create leaderboard view
CREATE VIEW leaderboard AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY points DESC, created_at ASC) as rank,
    id,
    full_name,
    points,
    plan_type
FROM profiles 
WHERE points > 0
ORDER BY points DESC, created_at ASC;

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_course_videos_course_id ON course_videos(course_id);
CREATE INDEX IF NOT EXISTS idx_course_videos_order ON course_videos(course_id, order_index);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_user ON user_video_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_video ON user_video_progress(video_id);
CREATE INDEX IF NOT EXISTS idx_user_points_user ON user_points(user_id);
CREATE INDEX IF NOT EXISTS idx_payments_user ON payments(user_id);
CREATE INDEX IF NOT EXISTS idx_profiles_points ON profiles(points DESC);

-- Enable Row Level Security
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;

-- RLS Policies for profiles
DROP POLICY IF EXISTS "Users can view own profile" ON profiles;
CREATE POLICY "Users can view own profile" ON profiles
    FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON profiles;
CREATE POLICY "Users can update own profile" ON profiles
    FOR UPDATE USING (auth.uid() = id);

-- RLS Policies for courses (public read)
DROP POLICY IF EXISTS "Anyone can view courses" ON courses;
CREATE POLICY "Anyone can view courses" ON courses
    FOR SELECT USING (true);

-- RLS Policies for course_videos (public read)
DROP POLICY IF EXISTS "Anyone can view course videos" ON course_videos;
CREATE POLICY "Anyone can view course videos" ON course_videos
    FOR SELECT USING (true);

-- RLS Policies for challenges (public read)
DROP POLICY IF EXISTS "Anyone can view challenges" ON challenges;
CREATE POLICY "Anyone can view challenges" ON challenges
    FOR SELECT USING (true);

-- RLS Policies for user_video_progress
DROP POLICY IF EXISTS "Users can view own progress" ON user_video_progress;
CREATE POLICY "Users can view own progress" ON user_video_progress
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own progress" ON user_video_progress;
CREATE POLICY "Users can insert own progress" ON user_video_progress
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own progress" ON user_video_progress;
CREATE POLICY "Users can update own progress" ON user_video_progress
    FOR UPDATE USING (auth.uid() = user_id);

-- RLS Policies for user_points
DROP POLICY IF EXISTS "Users can view own points" ON user_points;
CREATE POLICY "Users can view own points" ON user_points
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own points" ON user_points;
CREATE POLICY "Users can insert own points" ON user_points
    FOR INSERT WITH CHECK (auth.uid() = user_id);

-- RLS Policies for payments
DROP POLICY IF EXISTS "Users can view own payments" ON payments;
CREATE POLICY "Users can view own payments" ON payments
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own payments" ON payments;
CREATE POLICY "Users can insert own payments" ON payments
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own payments" ON payments;
CREATE POLICY "Users can update own payments" ON payments
    FOR UPDATE USING (auth.uid() = user_id);

-- Insert sample data

-- Sample courses
INSERT INTO courses (id, title, description, thumbnail_url, difficulty_level, is_coming_soon) VALUES
('550e8400-e29b-41d4-a716-446655440001', 'Complete Python Mastery', 'Master Python programming from basics to advanced concepts', 'https://images.unsplash.com/photo-1526379879527-8559ecfcaec0?w=400&h=200&fit=crop', 'Beginner', false),
('550e8400-e29b-41d4-a716-446655440002', 'Java Development Bootcamp', 'Comprehensive Java programming course with real-world projects', 'https://images.unsplash.com/photo-1517077304055-6e89abbf09b0?w=400&h=200&fit=crop', 'Intermediate', false),
('550e8400-e29b-41d4-a716-446655440003', 'Modern Web Development', 'Build modern web applications with HTML, CSS, and JavaScript', 'https://images.unsplash.com/photo-1547658719-da2b51169166?w=400&h=200&fit=crop', 'Beginner', false),
('550e8400-e29b-41d4-a716-446655440004', 'Data Science Fundamentals', 'Learn data analysis and machine learning with Python', 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=400&h=200&fit=crop', 'Advanced', true),
('550e8400-e29b-41d4-a716-446655440005', 'Mobile App Development', 'Create mobile apps for iOS and Android', 'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?w=400&h=200&fit=crop', 'Intermediate', true)
ON CONFLICT (id) DO NOTHING;

-- Sample course videos for Python course
INSERT INTO course_videos (course_id, title, description, video_url, order_index, points_reward) VALUES
('550e8400-e29b-41d4-a716-446655440001', 'Introduction to Python', 'Getting started with Python programming', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', 1, 10),
('550e8400-e29b-41d4-a716-446655440001', 'Variables and Data Types', 'Understanding Python variables and basic data types', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4', 2, 10),
('550e8400-e29b-41d4-a716-446655440001', 'Control Structures', 'Learning if statements, loops, and control flow', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', 3, 15)
ON CONFLICT (course_id, order_index) DO NOTHING;

-- Sample challenges
INSERT INTO challenges (title, description, difficulty_level, points_reward, problem_statement) VALUES
('Two Sum Problem', 'Find two numbers in an array that add up to a target', 'Easy', 50, 'Given an array of integers and a target sum, return the indices of two numbers that add up to the target.'),
('Binary Tree Traversal', 'Implement different tree traversal algorithms', 'Medium', 100, 'Implement in-order, pre-order, and post-order traversal for a binary tree.'),
('Dynamic Programming Challenge', 'Solve complex optimization problems', 'Hard', 200, 'Use dynamic programming to solve the coin change problem efficiently.')
ON CONFLICT DO NOTHING;
