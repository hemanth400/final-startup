/*
# Complete Skill Friend Platform Database Schema
This migration creates a comprehensive database schema for the Skill Friend learning platform including user management, courses, progress tracking, gamification, and payments.

## Query Description: 
Creates a complete learning management system with user profiles, course management, video tracking, gamification features, and payment processing. This is a foundational schema that supports user authentication, subscription management, progress tracking, and real-time leaderboards. No existing data will be affected as this is an initial setup.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "High"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Creates profiles table extending auth.users
- Creates courses, course_videos, and progress tracking tables
- Creates gamification system with challenges and points
- Creates payment and subscription management
- Implements comprehensive RLS policies
- Adds indexes for optimal performance

## Security Implications:
- RLS Status: Enabled on all tables
- Policy Changes: Yes - comprehensive row-level security
- Auth Requirements: Authenticated users only for most operations

## Performance Impact:
- Indexes: Added on foreign keys and frequently queried columns
- Triggers: Profile creation trigger, points aggregation trigger
- Estimated Impact: Optimal performance for expected workload
*/

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create user profiles table (extends auth.users)
CREATE TABLE IF NOT EXISTS profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT,
  avatar_url TEXT,
  plan_type TEXT DEFAULT 'free' CHECK (plan_type IN ('free', 'pro', 'enterprise')),
  points INTEGER DEFAULT 0,
  total_videos_watched INTEGER DEFAULT 0,
  total_courses_completed INTEGER DEFAULT 0,
  streak_days INTEGER DEFAULT 0,
  last_active_date DATE DEFAULT CURRENT_DATE,
  joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create courses table
CREATE TABLE IF NOT EXISTS courses (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  thumbnail_url TEXT,
  difficulty_level TEXT DEFAULT 'beginner' CHECK (difficulty_level IN ('beginner', 'intermediate', 'advanced')),
  category TEXT DEFAULT 'programming' CHECK (category IN ('programming', 'web-development', 'data-science', 'mobile-development')),
  price_monthly DECIMAL(10,2) DEFAULT 0,
  original_price DECIMAL(10,2) DEFAULT 0,
  is_coming_soon BOOLEAN DEFAULT false,
  is_active BOOLEAN DEFAULT true,
  total_videos INTEGER DEFAULT 0,
  estimated_duration_hours INTEGER DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create course videos table
CREATE TABLE IF NOT EXISTS course_videos (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  course_id UUID REFERENCES courses(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  video_url TEXT NOT NULL,
  thumbnail_url TEXT,
  duration_seconds INTEGER DEFAULT 0,
  order_index INTEGER NOT NULL,
  points_reward INTEGER DEFAULT 10,
  is_preview BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(course_id, order_index)
);

-- Create user video progress table
CREATE TABLE IF NOT EXISTS user_video_progress (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  video_id UUID REFERENCES course_videos(id) ON DELETE CASCADE NOT NULL,
  course_id UUID REFERENCES courses(id) ON DELETE CASCADE NOT NULL,
  progress_percentage INTEGER DEFAULT 0 CHECK (progress_percentage >= 0 AND progress_percentage <= 100),
  watch_time_seconds INTEGER DEFAULT 0,
  completed_at TIMESTAMP WITH TIME ZONE,
  last_watched_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(user_id, video_id)
);

-- Create challenges table
CREATE TABLE IF NOT EXISTS challenges (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  difficulty_level TEXT DEFAULT 'easy' CHECK (difficulty_level IN ('easy', 'medium', 'hard')),
  category TEXT DEFAULT 'programming',
  problem_statement TEXT,
  starter_code TEXT,
  solution_code TEXT,
  test_cases JSONB,
  points_reward INTEGER DEFAULT 50,
  icon_emoji TEXT DEFAULT '💻',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user challenge submissions table
CREATE TABLE IF NOT EXISTS user_challenge_submissions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  challenge_id UUID REFERENCES challenges(id) ON DELETE CASCADE NOT NULL,
  submitted_code TEXT NOT NULL,
  is_correct BOOLEAN DEFAULT false,
  points_earned INTEGER DEFAULT 0,
  submission_time TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  execution_time_ms INTEGER
);

-- Create user points history table
CREATE TABLE IF NOT EXISTS user_points (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  points INTEGER NOT NULL,
  source_type TEXT NOT NULL CHECK (source_type IN ('video', 'challenge', 'course_completion', 'streak', 'bonus')),
  source_id UUID,
  description TEXT,
  awarded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create payments table
CREATE TABLE IF NOT EXISTS payments (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  currency TEXT DEFAULT 'INR',
  status TEXT DEFAULT 'initiated' CHECK (status IN ('initiated', 'successful', 'failed', 'refunded')),
  razorpay_order_id TEXT,
  razorpay_payment_id TEXT,
  razorpay_signature TEXT,
  subscription_months INTEGER DEFAULT 1,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create subscriptions table
CREATE TABLE IF NOT EXISTS subscriptions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  plan_type TEXT NOT NULL CHECK (plan_type IN ('free', 'pro', 'enterprise')),
  start_date TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  end_date TIMESTAMP WITH TIME ZONE,
  is_active BOOLEAN DEFAULT true,
  payment_id UUID REFERENCES payments(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create leaderboard view
CREATE OR REPLACE VIEW leaderboard AS
SELECT 
  p.id,
  p.full_name,
  p.points,
  p.total_videos_watched,
  p.total_courses_completed,
  p.streak_days,
  ROW_NUMBER() OVER (ORDER BY p.points DESC, p.total_videos_watched DESC) as rank
FROM profiles p
WHERE p.points > 0
ORDER BY rank
LIMIT 100;

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_points ON profiles(points DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_plan_type ON profiles(plan_type);
CREATE INDEX IF NOT EXISTS idx_courses_category ON courses(category);
CREATE INDEX IF NOT EXISTS idx_courses_difficulty ON courses(difficulty_level);
CREATE INDEX IF NOT EXISTS idx_course_videos_course_id ON course_videos(course_id);
CREATE INDEX IF NOT EXISTS idx_course_videos_order ON course_videos(course_id, order_index);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_user_id ON user_video_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_course_id ON user_video_progress(course_id);
CREATE INDEX IF NOT EXISTS idx_user_points_user_id ON user_points(user_id);
CREATE INDEX IF NOT EXISTS idx_user_points_awarded_at ON user_points(awarded_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_user_id ON payments(user_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user_id ON subscriptions(user_id);
CREATE INDEX IF NOT EXISTS idx_challenges_difficulty ON challenges(difficulty_level);

-- Create trigger to automatically create profile on user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, avatar_url)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'avatar_url', '')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Create function to update user total points
CREATE OR REPLACE FUNCTION update_user_total_points()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE profiles 
  SET points = (
    SELECT COALESCE(SUM(points), 0) 
    FROM user_points 
    WHERE user_id = NEW.user_id
  ),
  updated_at = NOW()
  WHERE id = NEW.user_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to update total points when points are added
DROP TRIGGER IF EXISTS trigger_update_total_points ON user_points;
CREATE TRIGGER trigger_update_total_points
  AFTER INSERT ON user_points
  FOR EACH ROW EXECUTE FUNCTION update_user_total_points();

-- Enable Row Level Security (RLS)
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_challenge_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;

-- Create RLS Policies

-- Profiles: Users can read all profiles, but only update their own
CREATE POLICY "Profiles are viewable by everyone" ON profiles
  FOR SELECT USING (true);

CREATE POLICY "Users can update own profile" ON profiles
  FOR UPDATE USING (auth.uid() = id);

-- Courses: Everyone can read active courses
CREATE POLICY "Active courses are viewable by everyone" ON courses
  FOR SELECT USING (is_active = true);

-- Course videos: Everyone can read videos
CREATE POLICY "Course videos are viewable by everyone" ON course_videos
  FOR SELECT USING (true);

-- User video progress: Users can only see and modify their own progress
CREATE POLICY "Users can view own video progress" ON user_video_progress
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own video progress" ON user_video_progress
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own video progress" ON user_video_progress
  FOR UPDATE USING (auth.uid() = user_id);

-- Challenges: Everyone can read active challenges
CREATE POLICY "Active challenges are viewable by everyone" ON challenges
  FOR SELECT USING (is_active = true);

-- Challenge submissions: Users can only see and create their own submissions
CREATE POLICY "Users can view own challenge submissions" ON user_challenge_submissions
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create own challenge submissions" ON user_challenge_submissions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- User points: Users can read all points (for leaderboard), insert their own
CREATE POLICY "Points are viewable by everyone" ON user_points
  FOR SELECT USING (true);

CREATE POLICY "Users can insert own points" ON user_points
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Payments: Users can only see and create their own payments
CREATE POLICY "Users can view own payments" ON payments
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create own payments" ON payments
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own payments" ON payments
  FOR UPDATE USING (auth.uid() = user_id);

-- Subscriptions: Users can only see their own subscriptions
CREATE POLICY "Users can view own subscriptions" ON subscriptions
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create own subscriptions" ON subscriptions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Insert sample courses
INSERT INTO courses (title, description, thumbnail_url, difficulty_level, category, price_monthly, original_price, total_videos, estimated_duration_hours) VALUES 
('Complete Python Mastery', 'Master Python programming from basics to advanced concepts with hands-on projects and real-world applications.', 'https://images.unsplash.com/photo-1526379095098-d400fd0bf935?w=400&h=200&fit=crop', 'beginner', 'programming', 210, 500, 45, 40),
('Java Development Bootcamp', 'Comprehensive Java programming course covering OOP, Spring Framework, and enterprise applications.', 'https://images.unsplash.com/photo-1517077304055-6e89abbf09b0?w=400&h=200&fit=crop', 'intermediate', 'programming', 210, 600, 45, 50),
('Full Stack Web Development', 'Build modern web applications using HTML, CSS, JavaScript, React, Node.js, and databases.', 'https://images.unsplash.com/photo-1498050108023-c5249f4df085?w=400&h=200&fit=crop', 'intermediate', 'web-development', 210, 550, 45, 60),
('Data Science with Python', 'Learn data analysis, machine learning, and AI using Python, pandas, and scikit-learn.', 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=400&h=200&fit=crop', 'advanced', 'data-science', 250, 700, 45, 55),
('React Native Mobile Apps', 'Build cross-platform mobile applications using React Native and modern development practices.', 'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?w=400&h=200&fit=crop', 'advanced', 'mobile-development', 250, 650, 45, 45),
('Machine Learning Fundamentals', 'Comprehensive introduction to machine learning algorithms and practical applications.', 'https://images.unsplash.com/photo-1555949963-aa79dcee981c?w=400&h=200&fit=crop', 'advanced', 'data-science', 300, 800, 45, 70, true),
('DevOps Engineering', 'Master Docker, Kubernetes, CI/CD, and cloud deployment strategies for modern applications.', 'https://images.unsplash.com/photo-1667372393119-3d4c48d07fc9?w=400&h=200&fit=crop', 'advanced', 'programming', 300, 750, 45, 65, true);

-- Insert sample videos for Python course (assuming first course ID)
DO $$
DECLARE
    python_course_id UUID;
BEGIN
    SELECT id INTO python_course_id FROM courses WHERE title = 'Complete Python Mastery' LIMIT 1;
    
    IF python_course_id IS NOT NULL THEN
        INSERT INTO course_videos (course_id, title, description, video_url, duration_seconds, order_index, points_reward, is_preview) VALUES 
        (python_course_id, 'Introduction to Python', 'Welcome to Python programming! Learn about Python''s history and setup your development environment.', 'https://sample-videos.com/zip/10/mp4/SampleVideo_1280x720_1mb.mp4', 900, 1, 10, true),
        (python_course_id, 'Variables and Data Types', 'Understanding Python variables, numbers, strings, and basic data types.', 'https://sample-videos.com/zip/10/mp4/SampleVideo_1280x720_2mb.mp4', 1200, 2, 10, true),
        (python_course_id, 'Control Structures', 'Master if statements, loops, and conditional logic in Python.', 'https://sample-videos.com/zip/10/mp4/SampleVideo_1280x720_1mb.mp4', 1500, 3, 15, false),
        (python_course_id, 'Functions and Modules', 'Creating reusable code with functions and organizing code with modules.', 'https://sample-videos.com/zip/10/mp4/SampleVideo_1280x720_2mb.mp4', 1800, 4, 15, false),
        (python_course_id, 'Object-Oriented Programming', 'Introduction to classes, objects, and OOP principles in Python.', 'https://sample-videos.com/zip/10/mp4/SampleVideo_1280x720_1mb.mp4', 2100, 5, 20, false);
    END IF;
END $$;

-- Insert sample challenges
INSERT INTO challenges (title, description, difficulty_level, category, problem_statement, starter_code, solution_code, points_reward, icon_emoji) VALUES 
('Two Sum Problem', 'Find two numbers in an array that add up to a target sum', 'easy', 'algorithms', 'Given an array of integers and a target sum, return indices of two numbers that add up to target.', 'def two_sum(nums, target):\n    # Your code here\n    pass', 'def two_sum(nums, target):\n    seen = {}\n    for i, num in enumerate(nums):\n        complement = target - num\n        if complement in seen:\n            return [seen[complement], i]\n        seen[num] = i\n    return []', 50, '🎯'),
('Reverse String', 'Reverse a string using Python', 'easy', 'strings', 'Write a function that reverses a string. Input string is given as array of characters.', 'def reverse_string(s):\n    # Your code here\n    pass', 'def reverse_string(s):\n    left, right = 0, len(s) - 1\n    while left < right:\n        s[left], s[right] = s[right], s[left]\n        left += 1\n        right -= 1', 30, '🔄'),
('Valid Parentheses', 'Check if parentheses are properly balanced', 'medium', 'stacks', 'Given a string containing just characters ''('', '')'', ''{'', ''}'', ''['' and '']'', determine if input string is valid.', 'def is_valid(s):\n    # Your code here\n    pass', 'def is_valid(s):\n    stack = []\n    mapping = {")": "(", "}": "{", "]": "["}\n    for char in s:\n        if char in mapping:\n            if not stack or stack.pop() != mapping[char]:\n                return False\n        else:\n            stack.append(char)\n    return not stack', 75, '🧮');

-- Update updated_at timestamp function
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Add updated_at triggers
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_courses_updated_at BEFORE UPDATE ON courses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_payments_updated_at BEFORE UPDATE ON payments
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
