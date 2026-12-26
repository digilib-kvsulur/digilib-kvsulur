-- Rank students by XP earned, not by their current spendable balance or shop
-- inventory. Shop purchases never affect standings. Opening balances preserve
-- the XP already held when point transaction tracking was introduced.

CREATE OR REPLACE FUNCTION public.student_earned_xp(p_user_id uuid, p_period text DEFAULT 'lifetime')
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(SUM(GREATEST(pt.delta, 0)), 0)::bigint
  FROM public.point_transactions pt
  WHERE pt.user_id = p_user_id
    AND (p_period <> 'monthly' OR pt.created_at >= date_trunc('month', now()));
$$;
REVOKE ALL ON FUNCTION public.student_earned_xp(uuid, text) FROM PUBLIC, anon, authenticated;

-- Keep the old function name and arguments for existing clients, but calculate
-- the caller's rank using the same earned-XP score as the Rankings page.
CREATE OR REPLACE FUNCTION public.get_user_class_rank(user_class text, user_points integer)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE
    WHEN auth.uid() IS NULL OR me.id IS NULL THEN NULL
    ELSE 1 + COUNT(*) FILTER (
      WHERE public.student_earned_xp(other.id, 'lifetime') > public.student_earned_xp(me.id, 'lifetime')
    )::integer
  END
  FROM public.profiles me
  LEFT JOIN public.profiles other
    ON other.student_class = user_class
   AND other.role = 'student'
   AND other.is_approved = true
  WHERE me.id = auth.uid()
  GROUP BY me.id;
$$;
GRANT EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(id uuid, first_name text, last_name text, student_class text, avatar_url text, points bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url,
      public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END) AS points
    FROM public.profiles p
    WHERE p.role = 'student'
      AND p.is_approved = true
      AND (p_class IS NULL OR p.student_class = p_class)
    ORDER BY points DESC, p.first_name, p.last_name, p.id
    LIMIT 200;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_v2(text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_stats_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric, top_points bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    SELECT COUNT(*)::bigint,
      COALESCE(SUM(public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END)), 0)::bigint,
      COALESCE(ROUND(AVG(public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END)), 1), 0),
      COALESCE(MAX(public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END)), 0)::bigint
    FROM public.profiles p
    WHERE p.role = 'student' AND p.is_approved = true
      AND (p_class IS NULL OR p.student_class = p_class);
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_stats_v2(text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_class_league_v2(p_period text DEFAULT 'lifetime')
RETURNS TABLE(student_class text, total_points bigint, student_count bigint, avg_points numeric)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    SELECT p.student_class,
      SUM(public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END))::bigint,
      COUNT(*)::bigint,
      ROUND(AVG(public.student_earned_xp(p.id, CASE WHEN p_period = 'monthly' THEN 'monthly' ELSE 'lifetime' END)), 1)
    FROM public.profiles p
    WHERE p.role = 'student' AND p.is_approved = true AND COALESCE(p.student_class, '') <> ''
    GROUP BY p.student_class
    ORDER BY 2 DESC, p.student_class;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_class_league_v2(text) TO authenticated;
