-- Show each student's current spendable balance while keeping leaderboard
-- standings based on XP earned before XP Shop purchases.
DROP FUNCTION IF EXISTS public.get_leaderboard_v2(text, text);

CREATE FUNCTION public.get_leaderboard_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(
  id uuid,
  first_name text,
  last_name text,
  student_class text,
  avatar_url text,
  points bigint,
  rank_points bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url,
      COALESCE(p.points, 0)::bigint AS points,
      public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END) AS rank_points
    FROM public.profiles p
    WHERE p.role = 'student'
      AND p.is_approved = true
      AND (p_class IS NULL OR p.student_class = p_class)
    ORDER BY rank_points DESC, p.first_name, p.last_name, p.id
    LIMIT 200;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_v2(text, text) TO authenticated;
