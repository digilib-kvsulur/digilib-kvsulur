CREATE OR REPLACE FUNCTION public.buy_custom_xp_boost(p_duration_hours integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_cost integer;
  v_points integer;
  v_active_end timestamptz;
  v_boost_end timestamptz;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF p_duration_hours < 1 OR p_duration_hours > 168 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Choose a duration from 1 to 168 hours.');
  END IF;
  -- Interpolate between the existing 1h, 6h, 1d, 3d and 7d catalog prices.
  v_cost := CASE
    WHEN p_duration_hours <= 1 THEN 120
    WHEN p_duration_hours <= 6 THEN round(120 + (p_duration_hours - 1) * 56.0)::integer
    WHEN p_duration_hours <= 24 THEN round(400 + (p_duration_hours - 6) * (500.0 / 18))::integer
    WHEN p_duration_hours <= 72 THEN round(900 + (p_duration_hours - 24) * (1300.0 / 48))::integer
    ELSE round(2200 + (p_duration_hours - 72) * (2300.0 / 96))::integer
  END;
  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || v_user::text, 301));
  SELECT COALESCE(points, 0) INTO v_points FROM public.profiles WHERE id = v_user FOR UPDATE;
  IF v_points < v_cost THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP for this duration.');
  END IF;
  SELECT GREATEST(COALESCE(MAX(expires_at), now()), now()) INTO v_active_end
  FROM public.user_xp_boosts WHERE user_id = v_user;
  v_boost_end := v_active_end + make_interval(hours => p_duration_hours);
  UPDATE public.profiles SET points = points - v_cost WHERE id = v_user;
  INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp)
  VALUES (v_user, 'boost_2x_custom', v_cost);
  INSERT INTO public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
  VALUES (v_user, 'boost_2x_custom', 2, now(), v_boost_end, v_cost);
  RETURN jsonb_build_object('ok', true, 'item_key', 'boost_2x_custom', 'cost_xp', v_cost, 'boost_ends_at', v_boost_end);
END;
$$;
REVOKE ALL ON FUNCTION public.buy_custom_xp_boost(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.buy_custom_xp_boost(integer) TO authenticated;
