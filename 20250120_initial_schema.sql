/*
# Skill Friend Database Schema Migration
This migration creates the complete database structure for the Skill Friend learning platform including user management, courses, videos, progress tracking, challenges, payments, and leaderboard system.

## Query Description: 
This operation creates the foundational database schema for a learning platform. It includes user profiles, course management, video tracking, progress monitoring, challenge system, payment records, and leaderboard functionality. This is a comprehensive setup that enables features like video unlocking, progress tracking, mock tests, and user achievements.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "High"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- user_profiles: Extended user information beyond auth.users
- courses: Course catalog with pricing and metadata
- course_videos: Individual videos within courses (45 per course)
- user_video_progress: Track video completion and unlock status
- mock_tests: Tests after every 6 videos
- user_test_results: Test completion tracking
- challenges: Coding challenges with point rewards
- user_challenge_submissions: Challenge completion tracking
- user_points: Point accumulation system
- subscription_plans: Available plans (Free, Pro, Enterprise)
- user_subscriptions: User subscription tracking
- payments: Razorpay transaction records
- leaderboard_cache: Optimized leaderboard data

## Security Implications:
- RLS Status: Enabled on all tables
- Policy Changes: Yes - comprehensive RLS policies
- Auth Requirements: Integration with Supabase Auth

## Performance Impact:
- Indexes: Added on foreign keys and query-heavy columns
- Triggers: Added for automatic point calculation and leaderboard updates
- Estimated Impact: Optimized for read-heavy workloads typical of learning platforms
*/

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create user_profiles table (extends auth.users)
CREATE TABLE user_profiles (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT NOT NULL,
    full_name TEXT,
    avatar_url TEXT,
    plan_type TEXT DEFAULT 'free' CHECK (plan_type IN ('free', 'pro', 'enterprise')),
    total_points INTEGER DEFAULT 0,
    current_streak INTEGER DEFAULT 0,
    last_activity_date DATE DEFAULT CURRENT_DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create courses table
CREATE TABLE courses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL,
    difficulty_level TEXT CHECK (difficulty_level IN ('Beginner', 'Intermediate', 'Advanced', 'All Levels')),
    price_monthly DECIMAL(10,2) DEFAULT 210.00,
    original_price DECIMAL(10,2),
    thumbnail_url TEXT,
    total_videos INTEGER DEFAULT 45,
    is_coming_soon BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create course_videos table
CREATE TABLE course_videos (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    video_url TEXT NOT NULL,
    duration_seconds INTEGER,
    order_index INTEGER NOT NULL,
    points_reward INTEGER DEFAULT 10,
    is_free BOOLEAN DEFAULT FALSE, -- First 2 videos free for trial users
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user_video_progress table
CREATE TABLE user_video_progress (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    video_id UUID REFERENCES course_videos(id) ON DELETE CASCADE,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    completion_percentage DECIMAL(5,2) DEFAULT 0,
    is_completed BOOLEAN DEFAULT FALSE,
    is_unlocked BOOLEAN DEFAULT FALSE,
    unlocked_at TIMESTAMP WITH TIME ZONE,
    last_watched_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    watch_time_seconds INTEGER DEFAULT 0,
    UNIQUE(user_id, video_id)
);

-- Create mock_tests table
CREATE TABLE mock_tests (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    after_video_index INTEGER NOT NULL, -- Test appears after this video number
    questions JSONB NOT NULL, -- Array of questions with options and correct answers
    pass_percentage DECIMAL(5,2) DEFAULT 70.00,
    points_reward INTEGER DEFAULT 50,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user_test_results table
CREATE TABLE user_test_results (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    test_id UUID REFERENCES mock_tests(id) ON DELETE CASCADE,
    course_id UUID REFERENCES courses(id) ON DELETE CASCADE,
    score_percentage DECIMAL(5,2) NOT NULL,
    answers JSONB NOT NULL,
    is_passed BOOLEAN DEFAULT FALSE,
    completed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, test_id)
);

-- Create challenges table
CREATE TABLE challenges (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    difficulty_level TEXT CHECK (difficulty_level IN ('Easy', 'Medium', 'Hard')),
    programming_language TEXT NOT NULL,
    problem_statement TEXT NOT NULL,
    starter_code TEXT,
    test_cases JSONB NOT NULL, -- Array of input/output test cases
    points_reward INTEGER DEFAULT 100,
    icon_emoji TEXT DEFAULT '🚀',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user_challenge_submissions table
CREATE TABLE user_challenge_submissions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    challenge_id UUID REFERENCES challenges(id) ON DELETE CASCADE,
    submitted_code TEXT NOT NULL,
    is_successful BOOLEAN DEFAULT FALSE,
    test_results JSONB,
    points_earned INTEGER DEFAULT 0,
    submitted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, challenge_id)
);

-- Create user_points table for detailed point tracking
CREATE TABLE user_points (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    points INTEGER NOT NULL,
    source_type TEXT NOT NULL CHECK (source_type IN ('video_completion', 'test_completion', 'challenge_completion', 'streak_bonus')),
    source_id UUID, -- Reference to video, test, or challenge
    description TEXT,
    earned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create subscription_plans table
CREATE TABLE subscription_plans (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT NOT NULL,
    price_monthly DECIMAL(10,2) NOT NULL,
    features JSONB NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user_subscriptions table
CREATE TABLE user_subscriptions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    plan_id UUID REFERENCES subscription_plans(id),
    status TEXT DEFAULT 'active' CHECK (status IN ('active', 'cancelled', 'expired')),
    started_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE,
    razorpay_subscription_id TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create payments table
CREATE TABLE payments (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    razorpay_payment_id TEXT UNIQUE NOT NULL,
    razorpay_order_id TEXT,
    amount DECIMAL(10,2) NOT NULL,
    currency TEXT DEFAULT 'INR',
    status TEXT NOT NULL CHECK (status IN ('created', 'authorized', 'captured', 'refunded', 'failed')),
    payment_method TEXT,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create leaderboard_cache table for optimized leaderboard queries
CREATE TABLE leaderboard_cache (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    rank INTEGER NOT NULL,
    total_points INTEGER NOT NULL,
    full_name TEXT,
    avatar_url TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id)
);

-- Insert default subscription plans
INSERT INTO subscription_plans (name, price_monthly, features) VALUES
('Free Starter', 0.00, '["3 Free intro courses", "Basic coding challenges", "Community access", "Access to first 2 videos only"]'),
('Pro Learner', 210.00, '["All courses & content", "Advanced challenges", "Mock tests", "Verified certificates", "1:1 mentoring (2hrs/month)", "Full video access"]'),
('Enterprise', 999.99, '["Everything in Pro", "Custom learning paths", "Team management", "Advanced analytics", "Dedicated support", "Priority access"]');

-- Insert sample courses
INSERT INTO courses (title, description, category, difficulty_level, price_monthly, original_price, thumbnail_url, is_coming_soon) VALUES
('Complete Python Mastery', '4-week comprehensive Python course with projects, quizzes, and real-world applications', 'Python', 'Beginner', 210.00, 500.00, 'https://images.unsplash.com/photo-1526379095098-d400fd0bf935?w=400&h=250&fit=crop', FALSE),
('Java Development Bootcamp', 'Master Java from basics to advanced with enterprise-level project development', 'Java', 'Intermediate', 210.00, 600.00, 'https://images.unsplash.com/photo-1517077304055-6e89abbf09b0?w=400&h=250&fit=crop', FALSE),
('Full-Stack Web Development', 'Complete web development journey from HTML/CSS to React and Node.js', 'Web Development', 'All Levels', 210.00, 800.00, 'https://images.unsplash.com/photo-1547658719-da2b51169166?w=400&h=250&fit=crop', FALSE),
('Data Science with Python', 'Master data analysis, machine learning, and AI with Python', 'Data Science', 'Advanced', 210.00, 900.00, 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=400&h=250&fit=crop', TRUE),
('Mobile App Development', 'Build iOS and Android apps with React Native', 'Mobile Development', 'Intermediate', 210.00, 700.00, 'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?w=400&h=250&fit=crop', TRUE);

-- Insert sample challenges
INSERT INTO challenges (title, description, difficulty_level, programming_language, problem_statement, starter_code, test_cases, points_reward, icon_emoji) VALUES
('Python Snake Game', 'Build a classic snake game using Python and Pygame', 'Easy', 'Python', 'Create a snake game where the snake moves around the screen, eats food, and grows longer. The game should end when the snake hits the wall or itself.', 'import pygame\nimport random\n\n# Your code here\n\ndef main():\n    pass\n\nif __name__ == "__main__":\n    main()', '[{"input": "test_snake_movement", "expected_output": "snake moves correctly"}, {"input": "test_food_generation", "expected_output": "food appears randomly"}]', 100, '🐍'),
('Java Calculator', 'Create a GUI calculator with advanced operations', 'Medium', 'Java', 'Build a calculator application with basic arithmetic operations (+, -, *, /) and advanced functions like square root, power, etc.', 'import javax.swing.*;\nimport java.awt.*;\nimport java.awt.event.*;\n\npublic class Calculator {\n    // Your code here\n}', '[{"input": "2+3", "expected_output": "5"}, {"input": "10*5", "expected_output": "50"}, {"input": "sqrt(16)", "expected_output": "4"}]', 100, '☕'),
('React Todo App', 'Build a full-featured todo application with React', 'Hard', 'JavaScript', 'Create a React application that allows users to add, edit, delete, and mark todos as complete. Include filtering and local storage.', 'import React, { useState } from "react";\n\nfunction TodoApp() {\n  // Your code here\n  return (\n    <div>\n      {/* Your JSX here */}\n    </div>\n  );\n}\n\nexport default TodoApp;', '[{"input": "add_todo", "expected_output": "todo added successfully"}, {"input": "toggle_todo", "expected_output": "todo status toggled"}, {"input": "delete_todo", "expected_output": "todo deleted"}]', 100, '🌐');

-- Create indexes for better performance
CREATE INDEX idx_user_profiles_plan_type ON user_profiles(plan_type);
CREATE INDEX idx_user_profiles_total_points ON user_profiles(total_points DESC);
CREATE INDEX idx_course_videos_course_id ON course_videos(course_id);
CREATE INDEX idx_course_videos_order_index ON course_videos(order_index);
CREATE INDEX idx_user_video_progress_user_id ON user_video_progress(user_id);
CREATE INDEX idx_user_video_progress_course_id ON user_video_progress(course_id);
CREATE INDEX idx_user_challenge_submissions_user_id ON user_challenge_submissions(user_id);
CREATE INDEX idx_user_points_user_id ON user_points(user_id);
CREATE INDEX idx_leaderboard_cache_rank ON leaderboard_cache(rank);

-- Enable Row Level Security
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_video_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE mock_tests ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_test_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_challenge_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE leaderboard_cache ENABLE ROW LEVEL SECURITY;

-- RLS Policies

-- user_profiles policies
CREATE POLICY "Users can view their own profile" ON user_profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update their own profile" ON user_profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Users can insert their own profile" ON user_profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- courses policies
CREATE POLICY "Anyone can view courses" ON courses FOR SELECT USING (true);

-- course_videos policies
CREATE POLICY "Anyone can view videos" ON course_videos FOR SELECT USING (true);

-- user_video_progress policies
CREATE POLICY "Users can view their own progress" ON user_video_progress FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can update their own progress" ON user_video_progress FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own progress" ON user_video_progress FOR INSERT WITH CHECK (auth.uid() = user_id);

-- mock_tests policies
CREATE POLICY "Anyone can view mock tests" ON mock_tests FOR SELECT USING (true);

-- user_test_results policies
CREATE POLICY "Users can view their own test results" ON user_test_results FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own test results" ON user_test_results FOR INSERT WITH CHECK (auth.uid() = user_id);

-- challenges policies
CREATE POLICY "Anyone can view challenges" ON challenges FOR SELECT USING (true);

-- user_challenge_submissions policies
CREATE POLICY "Users can view their own submissions" ON user_challenge_submissions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own submissions" ON user_challenge_submissions FOR INSERT WITH CHECK (auth.uid() = user_id);

-- user_points policies
CREATE POLICY "Users can view their own points" ON user_points FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "System can insert user points" ON user_points FOR INSERT WITH CHECK (true);

-- subscription_plans policies
CREATE POLICY "Anyone can view subscription plans" ON subscription_plans FOR SELECT USING (true);

-- user_subscriptions policies
CREATE POLICY "Users can view their own subscriptions" ON user_subscriptions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own subscriptions" ON user_subscriptions FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own subscriptions" ON user_subscriptions FOR UPDATE USING (auth.uid() = user_id);

-- payments policies
CREATE POLICY "Users can view their own payments" ON payments FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert their own payments" ON payments FOR INSERT WITH CHECK (auth.uid() = user_id);

-- leaderboard_cache policies
CREATE POLICY "Anyone can view leaderboard" ON leaderboard_cache FOR SELECT USING (true);

-- Functions and Triggers

-- Function to handle user profile creation
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO user_profiles (id, email, full_name)
    VALUES (NEW.id, NEW.email, NEW.raw_user_meta_data->>'full_name');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for user profile creation
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Function to update user points
CREATE OR REPLACE FUNCTION update_user_points()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE user_profiles 
    SET total_points = total_points + NEW.points
    WHERE id = NEW.user_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for updating user points
CREATE TRIGGER on_points_earned
    AFTER INSERT ON user_points
    FOR EACH ROW EXECUTE FUNCTION update_user_points();

-- Function to update leaderboard cache
CREATE OR REPLACE FUNCTION update_leaderboard_cache()
RETURNS TRIGGER AS $$
BEGIN
    DELETE FROM leaderboard_cache WHERE user_id = NEW.id;
    
    INSERT INTO leaderboard_cache (user_id, rank, total_points, full_name, avatar_url)
    SELECT 
        id,
        ROW_NUMBER() OVER (ORDER BY total_points DESC) as rank,
        total_points,
        full_name,
        avatar_url
    FROM user_profiles 
    WHERE id = NEW.id;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for updating leaderboard
CREATE TRIGGER on_user_points_updated
    AFTER UPDATE OF total_points ON user_profiles
    FOR EACH ROW EXECUTE FUNCTION update_leaderboard_cache();
