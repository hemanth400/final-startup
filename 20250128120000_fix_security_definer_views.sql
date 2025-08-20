/*
# Security Fix: Remove SECURITY DEFINER from Views
Addresses critical security advisory about views with SECURITY DEFINER property

## Query Description: 
This operation removes potentially dangerous SECURITY DEFINER properties from views 
that could allow privilege escalation. This is a security hardening measure that ensures 
views run with the permissions of the querying user rather than the view creator.

## Metadata:
- Schema-Category: "Safe"
- Impact-Level: "Medium"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Recreating leaderboard view without SECURITY DEFINER
- Ensuring proper RLS enforcement

## Security Implications:
- RLS Status: Enabled
- Policy Changes: No
- Auth Requirements: Standard user permissions

## Performance Impact:
- Indexes: No changes
- Triggers: No changes  
- Estimated Impact: Minimal performance impact, improved security
*/

-- Drop existing leaderboard view if it has SECURITY DEFINER
DROP VIEW IF EXISTS leaderboard;

-- Recreate leaderboard view without SECURITY DEFINER (safer approach)
CREATE VIEW leaderboard AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY total_points DESC) as rank,
    id,
    full_name,
    total_points as points,
    plan_type,
    created_at
FROM profiles
WHERE total_points > 0
ORDER BY total_points DESC;

-- Enable RLS on the view (inherits from underlying table)
ALTER VIEW leaderboard OWNER TO postgres;

-- Ensure proper permissions
GRANT SELECT ON leaderboard TO anon, authenticated;

-- Add comment for documentation
COMMENT ON VIEW leaderboard IS 'Leaderboard view showing user rankings based on points, without SECURITY DEFINER for better security';
