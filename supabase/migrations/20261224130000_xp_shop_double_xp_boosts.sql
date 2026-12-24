-- Add several paid 2x XP boost durations. Boosts extend the active expiry
-- rather than stacking into a multiplier greater than 2x.

ALTER TABLE public.xp_shop_items
  DROP CONSTRAINT IF EXISTS xp_shop_items_category_check;
ALTER TABLE public.xp_shop_items
  ADD CONSTRAINT xp_shop_items_category_check
  CHECK (category IN ('perk', 'frame', 'title', 'name_style', 'xp_boost'));
ALTER TABLE public.xp_shop_items
  ADD COLUMN IF NOT EXISTS xp_multiplier numeric NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS duration_hours integer NOT NULL DEFAULT 0;

INSERT INTO public.xp_shop_items
  (key, category, name, description, cost_xp, sort_order, req_type, req_value, req_label, xp_multiplier, duration_hours)
VALUES
  ('boost_2x_1h',  'xp_boost', '2× XP Boost · 1 Hour',  'Earn double XP from eligible activities for 1 hour.',   120,  5, 'none', 0, NULL, 2,   1),
  ('boost_2x_6h',  'xp_boost', '2× XP Boost · 6 Hours', 'Earn double XP from eligible activities for 6 hours.',  400,  6, 'none', 0, NULL, 2,   6),
  ('boost_2x_1d',  'xp_boost', '2× XP Boost · 1 Day',   'Earn double XP from eligible activities for 24 hours.', 900,  7, 'none', 0, NULL, 2,  24),
  ('boost_2x_3d',  'xp_boost', '2× XP Boost · 3 Days',  'Earn double XP from eligible activities for 3 days.',  2200, 8, 'none', 0, NULL, 2,  72),
  ('boost_2x_7d',  'xp_boost', '2× XP Boost · 7 Days',  'Earn double XP from eligible activities for 7 days.',  4500, 9, 'none', 0, NULL, 2, 168)
ON CONFLICT (key) DO UPDATE SET
  category = EXCLUDED.category,
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  cost_xp = EXCLUDED.cost_xp,
  sort_order = EXCLUDED.sort_order,
  xp_multiplier = EXCLUDED.xp_multiplier,
  duration_hours = EXCLUDED.duration_hours;

-- XP boosts are temporary services, so they don't count as owned inventory
-- for the separate shop-item leaderboard bonus.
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
  WHERE purchase.user_id = p_user
    AND i.category <> 'xp_boost';
$$;
REVOKE ALL ON FUNCTION public.xp_shop_leaderboard_bonus(uuid) FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS public.user_xp_boosts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  item_key text NOT NULL REFERENCES public.xp_shop_items(key) ON DELETE CASCADE,
  multiplier numeric NOT NULL CHECK (multiplier > 1),
  starts_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  cost_xp integer NOT NULL CHECK (cost_xp > 0),
  purchased_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_user_xp_boosts_active
  ON public.user_xp_boosts (user_id, expires_at DESC);
ALTER TABLE public.user_xp_boosts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_xp_boosts FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS public.user_xp_boost_bonus_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  bonus_points integer NOT NULL CHECK (bonus_points > 0),
  awarded_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_user_xp_boost_bonus_events_user_time
  ON public.user_xp_boost_bonus_events (user_id, awarded_at);
ALTER TABLE public.user_xp_boost_bonus_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_xp_boost_bonus_events FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.apply_active_xp_boost()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_base_delta integer;
  v_multiplier numeric := 1;
  v_bonus integer;
BEGIN
  v_base_delta := COALESCE(NEW.points, 0) - COALESCE(OLD.points, 0);
  IF v_base_delta <= 0 THEN RETURN NEW; END IF;

  SELECT COALESCE(MAX(b.multiplier), 1)
  INTO v_multiplier
  FROM public.user_xp_boosts b
  WHERE b.user_id = NEW.id
    AND b.starts_at <= now()
    AND b.expires_at > now();

  IF v_multiplier <= 1 THEN RETURN NEW; END IF;

  v_bonus := ROUND(v_base_delta * (v_multiplier - 1))::integer;
  IF v_bonus > 0 THEN
    NEW.points := COALESCE(OLD.points, 0) + v_base_delta + v_bonus;
    INSERT INTO public.user_xp_boost_bonus_events (user_id, bonus_points)
    VALUES (NEW.id, v_bonus);
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.apply_active_xp_boost() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS profiles_apply_active_xp_boost ON public.profiles;
CREATE TRIGGER profiles_apply_active_xp_boost
BEFORE UPDATE OF points ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.apply_active_xp_boost();

CREATE OR REPLACE FUNCTION public.xp_shop_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_points int := 0;
  v_freezes int := 0;
  v_frame text;
  v_title text;
  v_name_style text;
  v_stats jsonb;
  v_items jsonb;
  v_active_xp_2x_until timestamptz;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0), active_frame, active_title, active_name_style
  INTO v_points, v_freezes, v_frame, v_title, v_name_style
  FROM public.profiles WHERE id = v_user;

  SELECT MAX(expires_at) INTO v_active_xp_2x_until
  FROM public.user_xp_boosts
  WHERE user_id = v_user AND starts_at <= now() AND expires_at > now();

  v_stats := public._xp_shop_user_stats(v_user);
  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'key', i.key,
      'category', i.category,
      'name', i.name,
      'description', i.description,
      'cost_xp', i.cost_xp,
      'xp_multiplier', i.xp_multiplier,
      'duration_hours', i.duration_hours,
      'req_type', i.req_type,
      'req_value', i.req_value,
      'req_label', i.req_label,
      'req_current', CASE i.req_type
        WHEN 'quizzes' THEN COALESCE((v_stats->>'quizzes')::int, 0)
        WHEN 'books' THEN COALESCE((v_stats->>'books')::int, 0)
        WHEN 'reviews' THEN COALESCE((v_stats->>'reviews')::int, 0)
        WHEN 'chapters' THEN COALESCE((v_stats->>'chapters')::int, 0)
        WHEN 'streak' THEN COALESCE((v_stats->>'streak')::int, 0)
        ELSE 0
      END,
      'req_met', CASE i.req_type
        WHEN 'none' THEN true
        WHEN 'quizzes' THEN COALESCE((v_stats->>'quizzes')::int, 0) >= i.req_value
        WHEN 'books' THEN COALESCE((v_stats->>'books')::int, 0) >= i.req_value
        WHEN 'reviews' THEN COALESCE((v_stats->>'reviews')::int, 0) >= i.req_value
        WHEN 'chapters' THEN COALESCE((v_stats->>'chapters')::int, 0) >= i.req_value
        WHEN 'streak' THEN COALESCE((v_stats->>'streak')::int, 0) >= i.req_value
        ELSE true
      END,
      'owned', CASE
        WHEN i.category IN ('perk', 'xp_boost') THEN false
        ELSE EXISTS (SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key)
      END,
      'equipped', (i.key = v_frame OR i.key = v_title OR i.key = v_name_style)
    ) ORDER BY i.sort_order
  ), '[]'::jsonb)
  INTO v_items
  FROM public.xp_shop_items i;

  RETURN jsonb_build_object(
    'points', v_points,
    'streak_freezes', v_freezes,
    'active_frame', v_frame,
    'active_title', v_title,
    'active_name_style', v_name_style,
    'active_xp_2x_until', v_active_xp_2x_until,
    'items', v_items
  );
END;
$$;
REVOKE ALL ON FUNCTION public.xp_shop_state() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.xp_shop_state() TO authenticated;

CREATE OR REPLACE FUNCTION public.buy_xp_shop_item(p_item_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_item public.xp_shop_items%ROWTYPE;
  v_points int;
  v_freezes int;
  v_stats jsonb;
  v_current_req int := 0;
  v_active_end timestamptz;
  v_boost_end timestamptz;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || v_user::text, 301));
  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'error', 'Item not found.'); END IF;

  IF v_item.req_type <> 'none' AND v_item.req_value > 0 THEN
    v_stats := public._xp_shop_user_stats(v_user);
    v_current_req := COALESCE((v_stats->>v_item.req_type)::int, 0);
    IF v_current_req < v_item.req_value THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Requirement not met: need ' || COALESCE(v_item.req_label, v_item.req_value || ' ' || v_item.req_type) || ' (' || v_current_req || '/' || v_item.req_value || ').');
    END IF;
  END IF;

  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0)
  INTO v_points, v_freezes
  FROM public.profiles WHERE id = v_user FOR UPDATE;
  IF v_points < v_item.cost_xp THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP! Need ' || v_item.cost_xp || ' XP.');
  END IF;

  PERFORM set_config('app.points_reason', 'XP Shop: Bought ' || v_item.name, true);
  IF v_item.category = 'xp_boost' THEN
    IF v_item.xp_multiplier <= 1 OR v_item.duration_hours <= 0 THEN
      RETURN jsonb_build_object('ok', false, 'error', 'This XP boost is not configured correctly.');
    END IF;
    SELECT GREATEST(COALESCE(MAX(expires_at), now()), now()) INTO v_active_end
    FROM public.user_xp_boosts WHERE user_id = v_user;
    v_boost_end := v_active_end + make_interval(hours => v_item.duration_hours);
    UPDATE public.profiles SET points = points - v_item.cost_xp WHERE id = v_user;
    INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp)
    VALUES (v_user, v_item.key, v_item.cost_xp);
    INSERT INTO public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
    VALUES (v_user, v_item.key, v_item.xp_multiplier, now(), v_boost_end, v_item.cost_xp);
    RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp, 'multiplier', v_item.xp_multiplier, 'boost_ends_at', v_boost_end);
  END IF;

  IF v_item.category = 'perk' AND v_item.key = 'streak_freeze' THEN
    IF v_freezes >= 2 THEN RETURN jsonb_build_object('ok', false, 'error', 'You already hold the maximum of 2 Streak Freezes.'); END IF;
    UPDATE public.profiles SET points = points - v_item.cost_xp, streak_freezes = streak_freezes + 1 WHERE id = v_user;
  ELSE
    IF EXISTS (SELECT 1 FROM public.user_xp_purchases WHERE user_id = v_user AND item_key = v_item.key) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You already own this item.');
    END IF;
    UPDATE public.profiles
    SET points = points - v_item.cost_xp,
        active_frame = CASE WHEN v_item.category = 'frame' THEN v_item.key ELSE active_frame END,
        active_title = CASE WHEN v_item.category = 'title' THEN v_item.key ELSE active_title END,
        active_name_style = CASE WHEN v_item.category = 'name_style' THEN v_item.key ELSE active_name_style END
    WHERE id = v_user;
  END IF;
  INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp)
  VALUES (v_user, v_item.key, v_item.cost_xp);
  RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp);
END;
$$;
REVOKE ALL ON FUNCTION public.buy_xp_shop_item(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.buy_xp_shop_item(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_period_points(p_since timestamptz)
RETURNS TABLE(user_id uuid, pts bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT u, SUM(p)::bigint FROM (
    SELECT gp.user_id AS u, COALESCE(gp.points_earned,0) AS p
      FROM public.game_plays gp WHERE gp.played_at >= p_since
    UNION ALL
    SELECT qr.user_id, COALESCE(qr.points_earned,0)
      FROM public.quiz_results qr WHERE qr.completed_at >= p_since
    UNION ALL
    SELECT rh.user_id, COALESCE(rh.points_earned, 20)
      FROM public.reading_history rh
      WHERE (rh.completed_date >= p_since::date OR rh.created_at >= p_since)
        AND rh.status = 'approved'
    UNION ALL
    SELECT ss.user_id, COALESCE(ss.points_earned,0)
      FROM public.study_sessions ss WHERE (ss.ended_at >= p_since OR ss.created_at >= p_since)
    UNION ALL
    SELECT cp.user_id, COALESCE(NULLIF(cp.points_earned, 0), c.reward_points, 0)
      FROM public.challenge_progress cp
      JOIN public.challenges c ON c.id = cp.challenge_id
      WHERE (cp.completed_at >= p_since OR cp.created_at >= p_since)
        AND (cp.is_completed = true OR cp.is_claimed = true)
    UNION ALL
    SELECT ba.user_id, COALESCE(b.points,0)
      FROM public.badge_awards ba
      JOIN public.badges b ON b.id = ba.badge_id
      WHERE ba.awarded_at >= p_since
    UNION ALL
    SELECT boost.user_id, boost.bonus_points
      FROM public.user_xp_boost_bonus_events boost
      WHERE boost.awarded_at >= p_since
  ) t(u, p)
  GROUP BY u;
$$;
GRANT EXECUTE ON FUNCTION public.get_period_points(timestamptz) TO authenticated;
