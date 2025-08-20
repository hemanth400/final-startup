import { createClient } from '@supabase/supabase-js'

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY

export const supabase = createClient(supabaseUrl, supabaseAnonKey)

// --- Auth Helpers ---
export const auth = {
  getSession: () => supabase.auth.getSession(),
  onAuthStateChange: (callback) => supabase.auth.onAuthStateChange(callback),
  signUp: (email, password, userData) => supabase.auth.signUp({
    email,
    password,
    options: { 
      data: userData,
      emailRedirectTo: `${window.location.origin}/`
    }
  }),
  signIn: (email, password) => supabase.auth.signInWithPassword({ email, password }),
  signOut: () => supabase.auth.signOut(),
}

// --- Database Helpers ---
export const db = {
  // Profiles
  getUserProfile: async (userId) => supabase.from('profiles').select('*').eq('id', userId).single(),
  createUserProfile: async (userId, profileData) => supabase.from('profiles').insert({ id: userId, ...profileData }).select(),
  updateUserProfile: async (userId, updates) => supabase.from('profiles').update(updates).eq('id', userId).select(),

  // Courses & Videos
  getCourses: async () => supabase.from('courses').select('*').order('created_at', { ascending: true }),
  getCourseVideos: async (courseId) => supabase.from('course_videos').select('*').eq('course_id', courseId).order('order_index'),

  // Progress
  getUserVideoProgress: async (userId, courseId) => supabase.from('user_video_progress').select('*').eq('user_id', userId).eq('course_id', courseId),
  getVideoProgress: async (userId, videoId) => supabase.from('user_video_progress').select('*').eq('user_id', userId).eq('video_id', videoId).single(),
  updateVideoProgress: async (userId, videoId, courseId, progress) => supabase.from('user_video_progress').upsert({ user_id: userId, video_id: videoId, course_id: courseId, ...progress }, { onConflict: 'user_id, video_id' }),
  
  // Challenges
  getChallenges: async () => supabase.from('challenges').select('*').order('created_at'),

  // Leaderboard
  getLeaderboard: async (limit = 10) => supabase.from('profiles').select('full_name, points').order('points', { ascending: false }).limit(limit),

  // Stats
  getTotalStudents: async () => {
    const { count, error } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true });
    return { data: count || 85000, error };
  },

  getTotalCourses: async () => {
    const { count, error } = await supabase
      .from('courses')
      .select('*', { count: 'exact', head: true });
    return { data: count || 150, error };
  },

  // Points
  addUserPoints: async (userId, points, sourceType, sourceId, description) => {
    // Add to user_points table
    const pointsResult = await supabase.from('user_points').insert({ 
      user_id: userId, 
      points, 
      source_type: sourceType, 
      source_id: sourceId, 
      description 
    });
    
    // Update total points in profiles
    const { data: currentProfile } = await supabase.from('profiles').select('points').eq('id', userId).single();
    const newTotal = (currentProfile?.points || 0) + points;
    await supabase.from('profiles').update({ points: newTotal }).eq('id', userId);
    
    return pointsResult;
  },

  // Payments
  createPayment: async (userId, paymentData) => supabase.from('payments').insert({ user_id: userId, ...paymentData }).select(),
  updatePayment: async (paymentId, updates) => supabase.from('payments').update(updates).eq('id', paymentId),
}
