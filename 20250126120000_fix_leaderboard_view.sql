/*
# Fix Leaderboard View Column Reference
Fixes the column reference error in the leaderboard view by using the correct column name.

## Query Description:
This operation will recreate the leaderboard view with the correct column reference. 
This is a safe operation that only affects the view definition and will not impact any data.
The view will now properly display user rankings based on their points.

## Metadata:
- Schema-Category: Safe
- Impact-Level: Low  
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Updating leaderboard view to reference 'points' column instead of 'total_points'
- No changes to underlying data or table structure

## Security Implications:
- RLS Status: Enabled (view inherits from profiles table)
- Policy Changes: No
- Auth Requirements: No changes

## Performance Impact:
- Indexes: No changes
- Triggers: No changes
- Estimated Impact: Minimal - only view definition update
*/

-- Drop the existing leaderboard view if it exists
DROP VIEW IF EXISTS leaderboard;

-- Recreate the leaderboard view with correct column reference
CREATE VIEW leaderboard AS
SELECT 
    id,
    full_name,
    points,
    ROW_NUMBER() OVER (ORDER BY points DESC, created_at ASC) as rank
FROM profiles 
WHERE points > 0
ORDER BY points DESC, created_at ASC;

-- Grant appropriate permissions
GRANT SELECT ON leaderboard TO authenticated;
GRANT SELECT ON leaderboard TO anon;
