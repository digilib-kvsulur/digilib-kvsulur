-- Give students leaderboard credit for XP Shop items they own.
-- Equipped cosmetics count at 1.5x their current shop price; unequipped
-- inventory counts at 0.5x. Perks in inventory use the 0.5x rate.

CREATE OR REPLACE FUNCTION public.xp_shop_leaderboard_bonus(p_user uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(ROUND(SUM(
    i.cost_xp::numeric * CASE
      WHEN i.key = p.active_frame
        OR i.key = p.active_title
        OR i.key = p.active_name_style THEN 1.5
      ELSE 0.5
    END
  )), 0)::bigint
  FROM public.user_xp_purchases purchase
  JOIN public.xp_shop_items i ON i.key = purchase.item_key
  JOIN public.profiles p ON p.id = purchase.user_id
  WHERE purchase.user_id = p_user;
$$;

REVOKE ALL ON FUNCTION public.xp_shop_leaderboard_bonus(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(id uuid, first_name text, last_name text, student_class text, avatar_url text, points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

  IF p_period = 'monthly' THEN
    v_since := date_trunc('month', now());
    RETURN QUERY
      SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url,
        (GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))
          + public.xp_shop_leaderboard_bonus(p.id))::bigint AS points
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND (p_class IS NULL OR p.student_class = p_class)
        AND (GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))
          + public.xp_shop_leaderboard_bonus(p.id)) > 0
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  ELSE
    RETURN QUERY
      SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url,
        (COALESCE(p.points, 0) + public.xp_shop_leaderboard_bonus(p.id))::bigint AS points
      FROM public.profiles p
      WHERE p.role = 'student' AND (p_class IS NULL OR p.student_class = p_class)
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  END IF;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_v2(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_stats_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric, top_points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_since := date_trunc('month', now());

  RETURN QUERY
    WITH ranked AS (
      SELECT (CASE WHEN p_period = 'monthly'
        THEN GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))
        ELSE COALESCE(p.points, 0) END
        + public.xp_shop_leaderboard_bonus(p.id))::bigint AS pts
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND (p_class IS NULL OR p.student_class = p_class)
    )
    SELECT COUNT(*)::bigint, COALESCE(SUM(pts), 0)::bigint,
      ROUND(COALESCE(AVG(pts), 0)::numeric, 1), COALESCE(MAX(pts), 0)::bigint
    FROM ranked;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_stats_v2(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_class_league_v2(p_period text DEFAULT 'lifetime')
RETURNS TABLE(student_class text, total_points bigint, student_count bigint, avg_points numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz := date_trunc('month', now());
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    WITH scores AS (
      SELECT p.student_class,
        (CASE WHEN p_period = 'monthly'
          THEN GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))
          ELSE COALESCE(p.points, 0) END
          + public.xp_shop_leaderboard_bonus(p.id))::bigint AS pts
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND COALESCE(p.student_class, '') <> ''
    )
    SELECT s.student_class, SUM(s.pts)::bigint, COUNT(*)::bigint,
      ROUND(SUM(s.pts)::numeric / GREATEST(COUNT(*), 1), 1)
    FROM scores s GROUP BY s.student_class ORDER BY 2 DESC;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_class_league_v2(text) TO authenticated;
