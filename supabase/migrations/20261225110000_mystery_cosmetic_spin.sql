-- Server-rolled, rate-limited cosmetic mystery gift.
ALTER TABLE public.user_xp_boosts
  DROP CONSTRAINT IF EXISTS user_xp_boosts_cost_xp_check;
ALTER TABLE public.user_xp_boosts
  ADD CONSTRAINT user_xp_boosts_cost_xp_check CHECK (cost_xp >= 0);

CREATE TABLE IF NOT EXISTS public.xp_cosmetic_spin_cooldowns (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  last_spun_at timestamptz NOT NULL,
  total_spins integer NOT NULL DEFAULT 0 CHECK (total_spins >= 0)
);
ALTER TABLE public.xp_cosmetic_spin_cooldowns ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.xp_cosmetic_spin_cooldowns FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS public.xp_cosmetic_spin_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  cost_xp integer NOT NULL CHECK (cost_xp >= 0),
  reward_type text NOT NULL CHECK (reward_type IN ('cosmetic', 'xp_boost')),
  reward_key text,
  reward_name text NOT NULL,
  rarity text,
  boost_ends_at timestamptz,
  spun_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS xp_cosmetic_spin_events_user_time_idx
  ON public.xp_cosmetic_spin_events (user_id, spun_at DESC);
ALTER TABLE public.xp_cosmetic_spin_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS xp_cosmetic_spin_events_read_own ON public.xp_cosmetic_spin_events;
CREATE POLICY xp_cosmetic_spin_events_read_own ON public.xp_cosmetic_spin_events
  FOR SELECT TO authenticated USING (user_id = auth.uid());
REVOKE ALL ON public.xp_cosmetic_spin_events FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.xp_cosmetic_spin_events TO authenticated;

CREATE OR REPLACE FUNCTION public.xp_cosmetic_spin_status()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_last_spin timestamptz;
  v_owned integer;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT c.last_spun_at INTO v_last_spin
  FROM public.xp_cosmetic_spin_cooldowns c WHERE c.user_id = v_user;
  SELECT COUNT(*)::integer INTO v_owned
  FROM public.xp_shop_items i
  WHERE i.is_shop_active
    AND i.category NOT IN ('perk', 'xp_boost')
    AND i.rarity IN ('common', 'rare', 'epic', 'legendary')
    AND NOT EXISTS (
      SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
    );
  RETURN jsonb_build_object(
    'cost_xp', 200,
    'cooldown_hours', 5,
    'last_spun_at', v_last_spin,
    'next_spin_at', CASE WHEN v_last_spin IS NULL THEN NULL ELSE v_last_spin + interval '5 hours' END,
    'available', v_last_spin IS NULL OR v_last_spin + interval '5 hours' <= now(),
    'available_cosmetics', v_owned
  );
END;
$$;
REVOKE ALL ON FUNCTION public.xp_cosmetic_spin_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.xp_cosmetic_spin_status() TO authenticated;

CREATE OR REPLACE FUNCTION public.spin_xp_cosmetic_gift()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_points integer;
  v_last_spin timestamptz;
  v_total_spins integer;
  v_total_weight integer;
  v_roll numeric;
  v_reward_type text;
  v_rarity text;
  v_item public.xp_shop_items%ROWTYPE;
  v_active_end timestamptz;
  v_boost_end timestamptz;
  v_reward_name text;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('cosmetic-spin:' || v_user::text, 722));

  SELECT COALESCE(p.points, 0) INTO v_points
  FROM public.profiles p WHERE p.id = v_user FOR UPDATE;
  SELECT c.last_spun_at, c.total_spins INTO v_last_spin, v_total_spins
  FROM public.xp_cosmetic_spin_cooldowns c WHERE c.user_id = v_user;
  IF v_last_spin IS NOT NULL AND v_last_spin + interval '5 hours' > now() THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'Your next mystery gift is not ready yet.',
      'next_spin_at', v_last_spin + interval '5 hours'
    );
  END IF;
  IF v_points < 200 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'A mystery gift costs 200 XP.');
  END IF;

  WITH rarity_weights(rarity, weight, sort_order) AS (
    VALUES ('common', 52, 1), ('rare', 28, 2), ('epic', 13, 3), ('legendary', 4, 4)
  ), available AS (
    SELECT rw.rarity, rw.weight, rw.sort_order
    FROM rarity_weights rw
    WHERE EXISTS (
      SELECT 1 FROM public.xp_shop_items i
      WHERE i.is_shop_active
        AND i.category NOT IN ('perk', 'xp_boost')
        AND i.rarity = rw.rarity
        AND NOT EXISTS (
          SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
        )
    )
    UNION ALL SELECT 'xp_boost', 3, 5
  )
  SELECT COALESCE(SUM(a.weight), 0) INTO v_total_weight FROM available a;
  v_roll := random() * v_total_weight;
  WITH rarity_weights(rarity, weight, sort_order) AS (
    VALUES ('common', 52, 1), ('rare', 28, 2), ('epic', 13, 3), ('legendary', 4, 4)
  ), available AS (
    SELECT rw.rarity, rw.weight, rw.sort_order
    FROM rarity_weights rw
    WHERE EXISTS (
      SELECT 1 FROM public.xp_shop_items i
      WHERE i.is_shop_active
        AND i.category NOT IN ('perk', 'xp_boost')
        AND i.rarity = rw.rarity
        AND NOT EXISTS (
          SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
        )
    )
    UNION ALL SELECT 'xp_boost', 3, 5
  ), weighted AS (
    SELECT a.rarity, SUM(a.weight) OVER (ORDER BY a.sort_order) AS edge
    FROM available a
  )
  SELECT w.rarity INTO v_reward_type
  FROM weighted w WHERE w.edge >= v_roll ORDER BY w.edge LIMIT 1;

  PERFORM set_config('app.points_reason', 'XP Shop: Mystery Gift spin', true);
  UPDATE public.profiles SET points = points - 200 WHERE id = v_user;

  IF v_reward_type = 'xp_boost' THEN
    SELECT GREATEST(COALESCE(MAX(b.expires_at), now()), now()) INTO v_active_end
    FROM public.user_xp_boosts b WHERE b.user_id = v_user;
    v_boost_end := v_active_end + interval '15 minutes';
    INSERT INTO public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
    VALUES (v_user, 'boost_2x_1h', 2, now(), v_boost_end, 0);
    v_reward_name := '2× XP · 15 minutes';
    INSERT INTO public.xp_cosmetic_spin_events (user_id, cost_xp, reward_type, reward_name, boost_ends_at)
    VALUES (v_user, 200, 'xp_boost', v_reward_name, v_boost_end);
  ELSE
    v_rarity := v_reward_type;
    SELECT i.* INTO v_item
    FROM public.xp_shop_items i
    WHERE i.is_shop_active
      AND i.category NOT IN ('perk', 'xp_boost')
      AND i.rarity = v_rarity
      AND NOT EXISTS (
        SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
      )
    ORDER BY random()
    LIMIT 1;
    IF NOT FOUND THEN
      -- Defensive fallback if the available pool changed during the draw.
      SELECT i.* INTO v_item
      FROM public.xp_shop_items i
      WHERE i.is_shop_active
        AND i.category NOT IN ('perk', 'xp_boost')
        AND i.rarity IN ('common', 'rare', 'epic', 'legendary')
        AND NOT EXISTS (
          SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
        )
      ORDER BY random() LIMIT 1;
    END IF;
    IF NOT FOUND THEN
      SELECT GREATEST(COALESCE(MAX(b.expires_at), now()), now()) INTO v_active_end
      FROM public.user_xp_boosts b WHERE b.user_id = v_user;
      v_boost_end := v_active_end + interval '15 minutes';
      INSERT INTO public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
      VALUES (v_user, 'boost_2x_1h', 2, now(), v_boost_end, 0);
      v_reward_type := 'xp_boost';
      v_reward_name := '2× XP · 15 minutes';
      INSERT INTO public.xp_cosmetic_spin_events (user_id, cost_xp, reward_type, reward_name, boost_ends_at)
      VALUES (v_user, 200, 'xp_boost', v_reward_name, v_boost_end);
    ELSE
      v_reward_type := 'cosmetic';
      v_reward_name := v_item.name;
      INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp)
      VALUES (v_user, v_item.key, 0);
      INSERT INTO public.xp_cosmetic_spin_events (user_id, cost_xp, reward_type, reward_key, reward_name, rarity)
      VALUES (v_user, 200, 'cosmetic', v_item.key, v_item.name, v_item.rarity);
    END IF;
  END IF;

  INSERT INTO public.xp_cosmetic_spin_cooldowns (user_id, last_spun_at, total_spins)
  VALUES (v_user, now(), 1)
  ON CONFLICT (user_id) DO UPDATE
  SET last_spun_at = EXCLUDED.last_spun_at,
      total_spins = public.xp_cosmetic_spin_cooldowns.total_spins + 1;

  RETURN jsonb_build_object(
    'ok', true,
    'reward_type', v_reward_type,
    'item_key', CASE WHEN v_reward_type = 'cosmetic' THEN v_item.key ELSE NULL END,
    'item_name', v_reward_name,
    'rarity', CASE WHEN v_reward_type = 'cosmetic' THEN v_item.rarity ELSE 'bonus' END,
    'cost_xp', 200,
    'boost_ends_at', v_boost_end,
    'next_spin_at', now() + interval '5 hours'
  );
END;
$$;
REVOKE ALL ON FUNCTION public.spin_xp_cosmetic_gift() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.spin_xp_cosmetic_gift() TO authenticated;
