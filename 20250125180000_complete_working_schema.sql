/*
# Complete Skill Friend Database Schema
This migration creates a complete, working database schema for the Skill Friend platform
with proper authentication integration and all necessary features.

## Query Description:
This operation will create a complete database schema from scratch. It safely handles
existing conflicting structures and rebuilds everything to ensure proper authentication
integration. The migration includes proper RLS policies and triggers for seamless
user experience.

## Metadata:
- Schema-Category: Structural
- Impact-Level: High
- Requires-Backup: true
- Reversible: false

## Structure Details:
- Complete profiles table with auth integration
- Courses and video management system
- Progress tracking and gamification
- Payment and subscription system
- Challenges and leaderboard functionality

## Security Implications:
- RLS Status: Enabled on all tables
- Policy Changes: Yes - comprehensive security policies
- Auth Requirements: Integrated with Supabase Auth

## Performance Impact:
- Indexes: Added for optimal query performance
- Triggers: Profile creation and point calculation triggers
- Estimated Impact: Significant improvement in app performance
*/

-- ============================================================================
-- SECTION 1: CLEANUP - Remove any conflicting structures
-- ============================================================================

-- Drop existing views that might conflict
DROP VIEW IF EXISTS leaderboard CASCADE;

-- Drop existing triggers
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP TRIGGER IF EXISTS update_user_points_trigger ON user_points;

-- Drop existing functions
DROP FUNCTION IF EXISTS handle_new_user() CASCADE;
DROP FUNCTION IF EXISTS update_user_total_points() CASCADE;

-- Drop existing tables in correct order (respecting foreign keys)
DROP TABLE IF EXISTS user_points CASCADE;
DROP TABLE IF EXISTS user_video_progress CASCADE;
DROP TABLE IF EXISTS course_videos CASCADE;
DROP TABLE IF EXISTS user_challenge_attempts CASCADE;
DROP TABLE IF EXISTS challenges CASCADE;
DROP TABLE IF EXISTS payments CASCADE;
DROP TABLE IF EXISTS courses CASCADE;
DROP TABLE IF EXISTS profiles CASCADE;

-- ============================================================================
-- SECTION 2: CORE TABLES
-- ============================================================================

-- Profiles Table (extends auth.users)
CREATE TABLE profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    full_name TEXT,
    email TEXT UNIQUE,
    plan_type TEXT DEFAULT 'free' CHECK (plan_type IN ('free', 'pro')),
    points INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Courses Table
CREATE TABLE courses (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    thumbnail_url TEXT,
    difficulty_level TEXT DEFAULT 'Beginner' CHECK (difficulty_level IN ('Beginner', 'Intermediate', 'Advanced')),
    price_monthly DECIMAL(10,2) DEFAULT 210.00,
    original_price DECIMAL(10,2) DEFAULT 999.00,
    is_coming_soon BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Course Videos Table
CREATE TABLE course_videos (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    video_url TEXT NOT NULL,
    order_index INTEGER NOT NULL,
    points_reward INTEGER DEFAULT 10,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(course_id, order_index)
);

-- User Video Progress Table
CREATE TABLE user_video_progress (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    video_id UUID REFERENCES course_videos(id) ON DELETE CASCADE,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    progress_percentage INTEGER DEFAULT 0 CHECK (progress_percentage >= 0 AND progress_percentage <= 100),
    completed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, video_id)
);

-- Challenges Table
CREATE TABLE challenges (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    difficulty_level TEXT DEFAULT 'Easy' CHECK (difficulty_level IN ('Easy', 'Medium', 'Hard')),
    points_reward INTEGER DEFAULT 50,
    icon_emoji TEXT DEFAULT '💻',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- User Challenge Attempts Table
CREATE TABLE user_challenge_attempts (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    challenge_id UUID REFERENCES challenges(id) ON DELETE CASCADE,
    completed BOOLEAN DEFAULT false,
    completed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, challenge_id)
);

-- User Points Table (for tracking point history)
CREATE TABLE user_points (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    points INTEGER NOT NULL,
    source_type TEXT NOT NULL CHECK (source_type IN ('video', 'challenge', 'bonus', 'referral')),
    source_id UUID,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Payments Table
CREATE TABLE payments (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    amount DECIMAL(10,2) NOT NULL,
    currency TEXT DEFAULT 'INR',
    status TEXT DEFAULT 'initiated' CHECK (status IN ('initiated', 'successful', 'failed', 'refunded')),
    razorpay_order_id TEXT,
    razorpay_payment_id TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- SECTION 3: INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX idx_profiles_email ON profiles(email);
CREATE INDEX idx_profiles_plan_type ON profiles(plan_type);
CREATE INDEX idx_course_videos_course_id ON course_videos(course_id);
CREATE INDEX idx_course_videos_order ON course_videos(course_id, order_index);
CREATE INDEX idx_user_video_progress_user_id ON user_video_progress(user_id);
CREATE INDEX idx_user_video_progress_course_id ON user_video_progress(course_id);
CREATE INDEX idx_user_points_user_id ON user_points(user_id);
CREATE INDEX idx_user_points_created_at ON user_points(created_at DESC);
CREATE INDEX idx_payments_user_id ON payments(user_id);
CREATE INDEX idx_payments_status ON payments(status);

-- ============================================================================
-- SECTION 4: ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_challenge_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;

-- Profiles policies
CREATE POLICY "Users can read their own profile" ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update their own profile" ON profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Users can insert their own profile" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- Courses policies (public read)
CREATE POLICY "Anyone can read courses" ON courses FOR SELECT USING (true);

-- Course videos policies (public read)
CREATE POLICY "Anyone can read course videos" ON course_videos FOR SELECT USING (true);

-- User video progress policies
CREATE POLICY "Users can read their own progress" ON user_video_progress FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own progress" ON user_video_progress FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own progress" ON user_video_progress FOR UPDATE USING (auth.uid() = user_id);

-- Challenges policies (public read)
CREATE POLICY "Anyone can read challenges" ON challenges FOR SELECT USING (true);

-- User challenge attempts policies
CREATE POLICY "Users can read their own attempts" ON user_challenge_attempts FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own attempts" ON user_challenge_attempts FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own attempts" ON user_challenge_attempts FOR UPDATE USING (auth.uid() = user_id);

-- User points policies
CREATE POLICY "Users can read their own points" ON user_points FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "System can insert points" ON user_points FOR INSERT WITH CHECK (true);

-- Payments policies
CREATE POLICY "Users can read their own payments" ON payments FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own payments" ON payments FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own payments" ON payments FOR UPDATE USING (auth.uid() = user_id);

-- ============================================================================
-- SECTION 5: FUNCTIONS AND TRIGGERS
-- ============================================================================

-- Function to handle new user creation
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO profiles (id, email, full_name)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1))
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to update user total points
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
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for new user creation
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Trigger for updating user points
CREATE TRIGGER update_user_points_trigger
    AFTER INSERT ON user_points
    FOR EACH ROW EXECUTE FUNCTION update_user_total_points();

-- ============================================================================
-- SECTION 6: VIEWS
-- ============================================================================

-- Leaderboard View
CREATE VIEW leaderboard AS
SELECT 
    p.id,
    p.full_name,
    p.points,
    ROW_NUMBER() OVER (ORDER BY p.points DESC, p.created_at ASC) as rank
FROM profiles p
WHERE p.points > 0
ORDER BY p.points DESC, p.created_at ASC;

-- ============================================================================
-- SECTION 7: SAMPLE DATA
-- ============================================================================

-- Insert sample courses
INSERT INTO courses (id, title, description, thumbnail_url, difficulty_level, price_monthly, original_price, is_coming_soon) VALUES
('11111111-1111-1111-1111-111111111111', 'Complete Python Mastery', 'Master Python programming from basics to advanced concepts with 45 comprehensive video lessons', 'https://images.unsplash.com/photo-1526379095098-d400fd0bf935?w=400&h=200&fit=crop', 'Beginner', 210.00, 999.00, false),
('22222222-2222-2222-2222-222222222222', 'Java Development Bootcamp', 'Comprehensive Java programming course covering OOP, data structures, and enterprise development', 'https://images.unsplash.com/photo-1517180102446-f3ece451e9d8?w=400&h=200&fit=crop', 'Intermediate', 210.00, 999.00, false),
('33333333-3333-3333-3333-333333333333', 'Full Stack Web Development', 'Learn modern web development with HTML, CSS, JavaScript, React, and Node.js', 'https://images.unsplash.com/photo-1593720213428-28a5b9e94613?w=400&h=200&fit=crop', 'Intermediate', 210.00, 999.00, false),
('44444444-4444-4444-4444-444444444444', 'Data Science with Python', 'Complete data science course covering pandas, numpy, matplotlib, and machine learning', 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=400&h=200&fit=crop', 'Advanced', 210.00, 999.00, true),
('55555555-5555-5555-5555-555555555555', 'Mobile App Development', 'Build cross-platform mobile apps with React Native and Flutter', 'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?w=400&h=200&fit=crop', 'Advanced', 210.00, 999.00, true);

-- Insert sample videos for Python course
INSERT INTO course_videos (id, course_id, title, video_url, order_index, points_reward) VALUES
('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Python Basics: Variables and Data Types', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', 1, 10),
('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '11111111-1111-1111-1111-111111111111', 'Control Structures: If Statements and Loops', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4', 2, 10),
('cccccccc-cccc-cccc-cccc-cccccccccccc', '11111111-1111-1111-1111-111111111111', 'Functions and Modules', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', 3, 15),
('dddddddd-dddd-dddd-dddd-dddddddddddd', '11111111-1111-1111-1111-111111111111', 'Object-Oriented Programming', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', 4, 15),
('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', '11111111-1111-1111-1111-111111111111', 'File Handling and Exceptions', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', 5, 15);

-- Insert sample videos for Java course
INSERT INTO course_videos (id, course_id, title, video_url, order_index, points_reward) VALUES
('ffffffff-ffff-ffff-ffff-ffffffffffff', '22222222-2222-2222-2222-222222222222', 'Java Fundamentals and Setup', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', 1, 10),
('gggggggg-gggg-gggg-gggg-gggggggggggg', '22222222-2222-2222-2222-222222222222', 'Classes and Objects', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', 2, 10),
('hhhhhhhh-hhhh-hhhh-hhhh-hhhhhhhhhhhh', '22222222-2222-2222-2222-222222222222', 'Inheritance and Polymorphism', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4', 3, 15),
('iiiiiiii-iiii-iiii-iiii-iiiiiiiiiiii', '22222222-2222-2222-2222-222222222222', 'Collections Framework', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Subaru.mp4', 4, 15),
('jjjjjjjj-jjjj-jjjj-jjjj-jjjjjjjjjjjj', '22222222-2222-2222-2222-222222222222', 'Multithreading and Concurrency', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4', 5, 15);

-- Insert sample videos for Web Development course
INSERT INTO course_videos (id, course_id, title, video_url, order_index, points_reward) VALUES
('kkkkkkkk-kkkk-kkkk-kkkk-kkkkkkkkkkkk', '33333333-3333-3333-3333-333333333333', 'HTML5 and Semantic Markup', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/VolkswagenGTIReview.mp4', 1, 10),
('llllllll-llll-llll-llll-llllllllllll', '33333333-3333-3333-3333-333333333333', 'CSS3 and Flexbox Layout', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WeAreGoingOnBullrun.mp4', 2, 10),
('mmmmmmmm-mmmm-mmmm-mmmm-mmmmmmmmmmmm', '33333333-3333-3333-3333-333333333333', 'JavaScript ES6+ Features', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WhatCarCanYouGetForAGrand.mp4', 3, 15),
('nnnnnnnn-nnnn-nnnn-nnnn-nnnnnnnnnnnn', '33333333-3333-3333-3333-333333333333', 'React Hooks and State Management', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', 4, 15),
('oooooooo-oooo-oooo-oooo-oooooooooooo', '33333333-3333-3333-3333-333333333333', 'Node.js and Express Server', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4', 5, 15);

-- Insert sample challenges
INSERT INTO challenges (id, title, description, difficulty_level, points_reward, icon_emoji) VALUES
('challenge1-1111-1111-1111-111111111111', 'FizzBuzz Challenge', 'Write a program that prints numbers 1-100, but replaces multiples of 3 with "Fizz" and multiples of 5 with "Buzz"', 'Easy', 25, '🔢'),
('challenge2-2222-2222-2222-222222222222', 'Palindrome Checker', 'Create a function that checks if a given string is a palindrome (reads the same forwards and backwards)', 'Easy', 30, '🔄'),
('challenge3-3333-3333-3333-333333333333', 'Binary Search Implementation', 'Implement the binary search algorithm to find an element in a sorted array', 'Medium', 50, '🔍'),
('challenge4-4444-4444-4444-444444444444', 'Linked List Reversal', 'Write a function to reverse a singly linked list in-place', 'Medium', 60, '🔗'),
('challenge5-5555-5555-5555-555555555555', 'Dynamic Programming: Fibonacci', 'Implement an efficient Fibonacci sequence calculator using dynamic programming', 'Hard', 100, '⚡');

-- Create a test user profile for demonstration (this will be automatically created when users sign up)
-- The trigger will handle profile creation, so we don't need to manually insert here

-- ============================================================================
-- VERIFICATION QUERIES (for testing)
-- ============================================================================

-- These are just comments showing what you can run to verify everything works:
-- SELECT * FROM profiles;
-- SELECT * FROM courses;
-- SELECT * FROM course_videos WHERE course_id = '11111111-1111-1111-1111-111111111111';
-- SELECT * FROM leaderboard;
-- SELECT * FROM challenges;

-- Grant necessary permissions
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO anon;
