/*
# Complete Skill Friend Database Schema
This creates a comprehensive database schema for the Skill Friend learning platform
with user authentication, courses, video progress tracking, gamification, and payments.

## Query Description:
Creates the complete database structure for Skill Friend platform including user profiles,
courses, videos, progress tracking, challenges, points system, and payment integration.
This is a clean setup for a new database with all necessary tables and relationships.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "High"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- profiles: User profile data extending Supabase auth
- courses: Course catalog with pricing and metadata
- course_videos: Individual videos within courses
- user_video_progress: User progress through videos
- challenges: Coding challenges for gamification
- user_points: Point tracking system
- payments: Payment transaction records
- subscriptions: User subscription management
- leaderboard: View for top performers

## Security Implications:
- RLS Status: Enabled on all tables
- Policy Changes: Yes - comprehensive RLS policies
- Auth Requirements: Integration with Supabase Auth

## Performance Impact:
- Indexes: Added on frequently queried columns
- Triggers: Auto-update timestamps and computed columns
- Estimated Impact: Optimized for read-heavy workloads
*/

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create custom types
CREATE TYPE plan_type AS ENUM ('free', 'pro', 'enterprise');
CREATE TYPE difficulty_level AS ENUM ('beginner', 'intermediate', 'advanced');
CREATE TYPE payment_status AS ENUM ('initiated', 'successful', 'failed', 'refunded');

-- Profiles table (extends auth.users)
CREATE TABLE IF NOT EXISTS profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    full_name TEXT,
    avatar_url TEXT,
    plan_type plan_type DEFAULT 'free'::plan_type,
    points INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Courses table
CREATE TABLE IF NOT EXISTS courses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    thumbnail_url TEXT,
    difficulty_level difficulty_level DEFAULT 'beginner'::difficulty_level,
    price_monthly DECIMAL(10,2) DEFAULT 0,
    original_price DECIMAL(10,2) DEFAULT 0,
    is_coming_soon BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Course videos table
CREATE TABLE IF NOT EXISTS course_videos (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    video_url TEXT,
    order_index INTEGER NOT NULL,
    duration_seconds INTEGER DEFAULT 0,
    points_reward INTEGER DEFAULT 10,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(course_id, order_index)
);

-- User video progress tracking
CREATE TABLE IF NOT EXISTS user_video_progress (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    video_id UUID REFERENCES course_videos(id) ON DELETE CASCADE,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    progress_percentage DECIMAL(5,2) DEFAULT 0,
    completed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, video_id)
);

-- Challenges table
CREATE TABLE IF NOT EXISTS challenges (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    difficulty_level difficulty_level DEFAULT 'beginner'::difficulty_level,
    points_reward INTEGER DEFAULT 50,
    icon_emoji TEXT DEFAULT '💻',
    problem_statement TEXT,
    starter_code TEXT,
    solution_code TEXT,
    test_cases JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- User points tracking
CREATE TABLE IF NOT EXISTS user_points (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    points INTEGER NOT NULL,
    source_type TEXT NOT NULL, -- 'video', 'challenge', 'bonus'
    source_id UUID,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Payments table
CREATE TABLE IF NOT EXISTS payments (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    amount DECIMAL(10,2) NOT NULL,
    currency TEXT DEFAULT 'INR',
    status payment_status DEFAULT 'initiated'::payment_status,
    razorpay_order_id TEXT,
    razorpay_payment_id TEXT,
    razorpay_signature TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Subscriptions table
CREATE TABLE IF NOT EXISTS subscriptions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    plan_type plan_type NOT NULL,
    started_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE,
    is_active BOOLEAN DEFAULT true,
    payment_id UUID REFERENCES payments(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_plan_type ON profiles(plan_type);
CREATE INDEX IF NOT EXISTS idx_course_videos_course_id ON course_videos(course_id);
CREATE INDEX IF NOT EXISTS idx_course_videos_order ON course_videos(course_id, order_index);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_user_id ON user_video_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_user_video_progress_course_id ON user_video_progress(course_id);
CREATE INDEX IF NOT EXISTS idx_user_points_user_id ON user_points(user_id);
CREATE INDEX IF NOT EXISTS idx_user_points_created_at ON user_points(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_user_id ON payments(user_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user_id ON subscriptions(user_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_active ON subscriptions(user_id, is_active);

-- Create leaderboard view
CREATE OR REPLACE VIEW leaderboard AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY p.points DESC) as rank,
    p.id,
    p.full_name,
    p.points,
    p.plan_type
FROM profiles p
WHERE p.points > 0
ORDER BY p.points DESC;

-- Function to update user points in profiles table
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

-- Trigger to auto-update user points
DROP TRIGGER IF EXISTS trigger_update_user_points ON user_points;
CREATE TRIGGER trigger_update_user_points
    AFTER INSERT ON user_points
    FOR EACH ROW
    EXECUTE FUNCTION update_user_total_points();

-- Function to auto-update timestamps
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply updated_at triggers to relevant tables
DROP TRIGGER IF EXISTS trigger_update_profiles_updated_at ON profiles;
CREATE TRIGGER trigger_update_profiles_updated_at
    BEFORE UPDATE ON profiles
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_courses_updated_at ON courses;
CREATE TRIGGER trigger_update_courses_updated_at
    BEFORE UPDATE ON courses
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_course_videos_updated_at ON course_videos;
CREATE TRIGGER trigger_update_course_videos_updated_at
    BEFORE UPDATE ON course_videos
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_user_video_progress_updated_at ON user_video_progress;
CREATE TRIGGER trigger_update_user_video_progress_updated_at
    BEFORE UPDATE ON user_video_progress
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_challenges_updated_at ON challenges;
CREATE TRIGGER trigger_update_challenges_updated_at
    BEFORE UPDATE ON challenges
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_payments_updated_at ON payments;
CREATE TRIGGER trigger_update_payments_updated_at
    BEFORE UPDATE ON payments
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS trigger_update_subscriptions_updated_at ON subscriptions;
CREATE TRIGGER trigger_update_subscriptions_updated_at
    BEFORE UPDATE ON subscriptions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Enable Row Level Security (RLS)
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;

-- RLS Policies

-- Profiles: Users can read/update their own profile, everyone can read public info
DROP POLICY IF EXISTS "Users can view their own profile" ON profiles;
CREATE POLICY "Users can view their own profile" ON profiles
    FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update their own profile" ON profiles;
CREATE POLICY "Users can update their own profile" ON profiles
    FOR UPDATE USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert their own profile" ON profiles;
CREATE POLICY "Users can insert their own profile" ON profiles
    FOR INSERT WITH CHECK (auth.uid() = id);

-- Courses: Public read access
DROP POLICY IF EXISTS "Anyone can view courses" ON courses;
CREATE POLICY "Anyone can view courses" ON courses
    FOR SELECT USING (true);

-- Course videos: Public read access
DROP POLICY IF EXISTS "Anyone can view course videos" ON course_videos;
CREATE POLICY "Anyone can view course videos" ON course_videos
    FOR SELECT USING (true);

-- User video progress: Users can manage their own progress
DROP POLICY IF EXISTS "Users can view their own progress" ON user_video_progress;
CREATE POLICY "Users can view their own progress" ON user_video_progress
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own progress" ON user_video_progress;
CREATE POLICY "Users can update their own progress" ON user_video_progress
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own progress" ON user_video_progress;
CREATE POLICY "Users can insert their own progress" ON user_video_progress
    FOR UPDATE USING (auth.uid() = user_id);

-- Challenges: Public read access
DROP POLICY IF EXISTS "Anyone can view challenges" ON challenges;
CREATE POLICY "Anyone can view challenges" ON challenges
    FOR SELECT USING (true);

-- User points: Users can view their own points, insert is handled by triggers
DROP POLICY IF EXISTS "Users can view their own points" ON user_points;
CREATE POLICY "Users can view their own points" ON user_points
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own points" ON user_points;
CREATE POLICY "Users can insert their own points" ON user_points
    FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Payments: Users can manage their own payments
DROP POLICY IF EXISTS "Users can view their own payments" ON payments;
CREATE POLICY "Users can view their own payments" ON payments
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own payments" ON payments;
CREATE POLICY "Users can insert their own payments" ON payments
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own payments" ON payments;
CREATE POLICY "Users can update their own payments" ON payments
    FOR UPDATE USING (auth.uid() = user_id);

-- Subscriptions: Users can manage their own subscriptions
DROP POLICY IF EXISTS "Users can view their own subscriptions" ON subscriptions;
CREATE POLICY "Users can view their own subscriptions" ON subscriptions
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own subscriptions" ON subscriptions;
CREATE POLICY "Users can insert their own subscriptions" ON subscriptions
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own subscriptions" ON subscriptions;
CREATE POLICY "Users can update their own subscriptions" ON subscriptions
    FOR UPDATE USING (auth.uid() = user_id);

-- Insert sample data
INSERT INTO courses (title, description, thumbnail_url, difficulty_level, price_monthly, original_price, is_coming_soon) VALUES
('Complete Python Mastery', 'Master Python programming from basics to advanced concepts with hands-on projects and real-world applications.', 'https://images.unsplash.com/photo-1526379095098-d400fd0bf935?w=400&h=200&fit=crop', 'beginner', 210, 999, false),
('Java Development Bootcamp', 'Comprehensive Java programming course covering OOP, frameworks, and enterprise development.', 'https://images.unsplash.com/photo-1517077304055-6e89abbf09b0?w=400&h=200&fit=crop', 'intermediate', 210, 999, false),
('Full Stack Web Development', 'Learn modern web development with HTML, CSS, JavaScript, React, and Node.js.', 'https://images.unsplash.com/photo-1627398242454-45a1465c2479?w=400&h=200&fit=crop', 'intermediate', 210, 999, false),
('Data Science with Python', 'Advanced data science techniques using Python, pandas, NumPy, and machine learning.', 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=400&h=200&fit=crop', 'advanced', 210, 999, true),
('Mobile App Development', 'Build cross-platform mobile apps with React Native and Flutter.', 'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?w=400&h=200&fit=crop', 'intermediate', 210, 999, true);

-- Insert sample video content for courses
DO $$
DECLARE
    course_record RECORD;
    video_titles TEXT[] := ARRAY[
        'Introduction and Setup', 'Variables and Data Types', 'Control Flow Basics', 'Functions and Scope',
        'Object-Oriented Programming', 'Error Handling', 'File Operations', 'Modules and Packages',
        'Database Connections', 'Web APIs Integration', 'Testing Fundamentals', 'Performance Optimization',
        'Advanced Concepts', 'Design Patterns', 'Best Practices', 'Project Structure',
        'Version Control', 'Debugging Techniques', 'Security Fundamentals', 'Deployment Basics',
        'Production Considerations', 'Monitoring and Logging', 'Code Review Process', 'Documentation',
        'Advanced Features', 'Framework Integration', 'Performance Tuning', 'Scalability Concepts',
        'Real-world Project 1', 'Real-world Project 2', 'Real-world Project 3', 'Industry Standards',
        'Career Guidance', 'Portfolio Building', 'Interview Preparation', 'Networking Tips',
        'Continuous Learning', 'Community Engagement', 'Open Source Contribution', 'Personal Branding',
        'Advanced Debugging', 'Code Optimization', 'System Design', 'Final Capstone Project',
        'Course Completion'
    ];
    i INTEGER;
BEGIN
    FOR course_record IN SELECT id FROM courses WHERE NOT is_coming_soon LOOP
        FOR i IN 1..45 LOOP
            INSERT INTO course_videos (course_id, title, description, video_url, order_index, duration_seconds, points_reward)
            VALUES (
                course_record.id,
                video_titles[i],
                'Detailed explanation of ' || video_titles[i] || ' with practical examples and exercises.',
                'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
                i,
                (800 + (RANDOM() * 1200))::INTEGER, -- 800-2000 seconds
                CASE 
                    WHEN i <= 10 THEN 10
                    WHEN i <= 30 THEN 15
                    ELSE 20
                END
            );
        END LOOP;
    END LOOP;
END $$;

-- Insert sample challenges
INSERT INTO challenges (title, description, difficulty_level, points_reward, icon_emoji, problem_statement) VALUES
('FizzBuzz Challenge', 'Classic programming problem to test basic logic and loops.', 'beginner', 50, '🔥', 'Write a program that prints numbers 1-100, but for multiples of 3 print "Fizz", for multiples of 5 print "Buzz", and for multiples of both print "FizzBuzz".'),
('Palindrome Checker', 'Check if a given string reads the same forwards and backwards.', 'beginner', 75, '🔄', 'Create a function that determines whether a given string is a palindrome, ignoring spaces and case.'),
('Binary Search Implementation', 'Implement the efficient binary search algorithm.', 'intermediate', 100, '🔍', 'Implement binary search algorithm to find a target value in a sorted array.'),
('Linked List Reversal', 'Reverse a singly linked list in-place.', 'intermediate', 150, '🔗', 'Given the head of a singly linked list, reverse the list and return the new head.'),
('Dynamic Programming: Fibonacci', 'Solve Fibonacci sequence using dynamic programming.', 'advanced', 200, '📈', 'Calculate the nth Fibonacci number using dynamic programming for optimal time complexity.');

-- Function to handle new user signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO profiles (id, full_name, avatar_url)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
        COALESCE(NEW.raw_user_meta_data->>'avatar_url', '')
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for new user signup
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();
