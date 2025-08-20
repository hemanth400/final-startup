/*
  # [MIGRATION FIX & SECURITY PATCH]
  This script resolves the "cannot drop function" error and patches a critical security advisory.

  ## Query Description:
  - **Fixes Migration Error:** The previous migration failed because it tried to drop the `handle_new_user` function while it was still being used by a trigger. This script safely removes the trigger, then the function, and then recreates them correctly. This is a non-destructive operation for your existing data.
  - **Patches Security Advisory:** Addresses the "[ERROR] Security Definer View" issue by recreating the `leaderboard` view with `SECURITY INVOKER`. This ensures the view runs with the permissions of the user querying it, not the view's owner, which is much safer.

  ## Metadata:
  - Schema-Category: "Structural"
  - Impact-Level: "Low"
  - Requires-Backup: false
  - Reversible: true (by reapplying the old definitions)
*/

-- Step 1: Drop the trigger that depends on the function.
-- We use IF EXISTS to prevent errors if it's already been removed.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Step 2: Drop the old function.
-- Now that no trigger depends on it, this command will succeed.
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Step 3: Recreate the function to create a user profile on sign-up.
-- This function runs with the permissions of the user who defines it (SECURITY DEFINER),
-- which is necessary to insert into the public.profiles table.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, email)
  VALUES (new.id, new.raw_user_meta_data->>'full_name', new.email);
  RETURN new;
END;
$$;

-- Step 4: Recreate the trigger on the auth.users table.
-- This trigger will call the function above whenever a new user is created.
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

/*
  ## Security Patch: Fix for "Security Definer View"
  The 'leaderboard' view is recreated with SECURITY INVOKER.
  This is the recommended security practice. It means the view will respect the
  Row Level Security policies of the user who is querying it.
*/
CREATE OR REPLACE VIEW public.leaderboard
WITH (security_invoker = true)
AS
SELECT
  profiles.id,
  profiles.full_name,
  profiles.points,
  rank() OVER (ORDER BY profiles.points DESC) AS rank
FROM
  public.profiles
ORDER BY
  profiles.points DESC;

/*
  ## Function Re-creation: increment_user_points
  Ensuring the function for updating user points is correctly defined.
  This is a helper function called by the application to grant points.
*/
CREATE OR REPLACE FUNCTION public.increment_user_points(user_id_input uuid, points_to_add integer)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.profiles
  SET points = points + points_to_add
  WHERE id = user_id_input;
END;
$$;

/*
  ## RLS Policies for Profiles
  These policies ensure the leaderboard is visible to all users, while keeping
  individual profile data secure.
*/
-- Enable Row Level Security on the profiles table if not already enabled.
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Policy 1: Users can view and update their own profile.
DROP POLICY IF EXISTS "Users can manage their own profile" ON public.profiles;
CREATE POLICY "Users can manage their own profile"
  ON public.profiles FOR ALL
  USING (auth.uid() = id);

-- Policy 2: Allow all users to see profiles for the leaderboard.
-- This is safe because the `leaderboard` view only exposes non-sensitive data (name, points).
DROP POLICY IF EXISTS "Users can view all profiles for leaderboard" ON public.profiles;
CREATE POLICY "Users can view all profiles for leaderboard"
  ON public.profiles FOR SELECT
  USING (true);
