-- One-time Christmas gift: 500 XP plus a random unowned cosmetic.
CREATE TABLE IF NOT EXISTS public.christmas_gift_claims (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  claimed_at timestamptz NOT NULL DEFAULT now(),
  xp_awarded integer NOT NULL,
  cosmetic_key text,
  cosmetic_name text NOT NULL
);
ALTER TABLE public.christmas_gift_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.christmas_gift_claims FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.christmas_gift_status()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_user uuid := auth.uid();
  v_now timestamp := now() AT TIME ZONE 'Asia/Kolkata';
  v_claim public.christmas_gift_claims%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_user AND role = 'student') THEN
    RAISE EXCEPTION 'Student account required';
  END IF;
  SELECT * INTO v_claim FROM public.christmas_gift_claims WHERE user_id = v_user;
  RETURN jsonb_build_object(
    'opens_at', '2026-12-27T19:00:00+05:30',
    'closes_at', '2026-12-28T00:00:00+05:30',
    'opened', v_now >= timestamp '2026-12-27 19:00:00',
    'claimable', v_now >= timestamp '2026-12-27 19:00:00' AND v_now < timestamp '2026-12-28 00:00:00' AND v_claim.user_id IS NULL,
    'claimed', v_claim.user_id IS NOT NULL,
    'xp_awarded', v_claim.xp_awarded,
    'cosmetic_name', v_claim.cosmetic_name
  );
END;
$$;
REVOKE ALL ON FUNCTION public.christmas_gift_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.christmas_gift_status() TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_christmas_gift()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_user uuid := auth.uid();
  v_now timestamp := now() AT TIME ZONE 'Asia/Kolkata';
  v_item public.xp_shop_items%ROWTYPE;
  v_xp integer := 500;
  v_name text;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_user AND role = 'student' AND is_approved = true FOR UPDATE) THEN
    RAISE EXCEPTION 'Student account required';
  END IF;
  IF v_now < timestamp '2026-12-27 19:00:00' OR v_now >= timestamp '2026-12-28 00:00:00' THEN
    RAISE EXCEPTION 'The Christmas gift is available from 7 PM until midnight IST';
  END IF;
  IF EXISTS (SELECT 1 FROM public.christmas_gift_claims WHERE user_id = v_user) THEN
    RAISE EXCEPTION 'Christmas gift already claimed';
  END IF;

  SELECT i.* INTO v_item
  FROM public.xp_shop_items i
  WHERE i.is_shop_active AND i.category NOT IN ('perk', 'xp_boost')
    AND NOT EXISTS (SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key)
  ORDER BY random() LIMIT 1;
  IF FOUND THEN
    v_name := v_item.name;
    INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp) VALUES (v_user, v_item.key, 0);
  ELSE
    v_xp := 750;
    v_name := 'Bonus XP (all cosmetics owned)';
  END IF;

  PERFORM set_config('app.points_reason', 'Christmas gift', true);
  UPDATE public.profiles SET points = COALESCE(points, 0) + v_xp WHERE id = v_user;
  INSERT INTO public.christmas_gift_claims (user_id, xp_awarded, cosmetic_key, cosmetic_name)
  VALUES (v_user, v_xp, v_item.key, v_name);
  RETURN jsonb_build_object('success', true, 'xp_awarded', v_xp, 'cosmetic_name', v_name);
END;
$$;
REVOKE ALL ON FUNCTION public.claim_christmas_gift() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_christmas_gift() TO authenticated;
