-- Reprice XP Shop based on real KV Sulur leaderboard XP (top students: 15,000–27,755 XP),
-- add new Rings, Titles, and Nameplate Color Styles, and expose a fast RPC for leaderboards.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS active_name_style text;

ALTER TABLE public.xp_shop_items
  DROP CONSTRAINT IF EXISTS xp_shop_items_category_check;
ALTER TABLE public.xp_shop_items
  ADD CONSTRAINT xp_shop_items_category_check
  CHECK (category IN ('perk', 'frame', 'title', 'name_style'));

-- Upsert balanced catalog (existing ownership in user_xp_purchases is preserved!)
INSERT INTO public.xp_shop_items (key, category, name, description, cost_xp, sort_order) VALUES
  -- Perks
  ('streak_freeze',       'perk',       'Streak Freeze',        'Protects your reading streak if you miss 1 day (max 2 held).', 1500, 1),

  -- Avatar Rings / Frames
  ('frame_emerald',       'frame',      'Emerald Forest Ring',  'Crisp emerald ring around your avatar on leaderboards.',        1200, 10),
  ('frame_sky',           'frame',      'Sky Pulse Ring',       'Bright sky-cyan ring for active weekly readers.',               2500, 11),
  ('frame_cosmic',        'frame',      'Cosmic Indigo Glow',   'Glowing indigo-violet frame on dashboards & leaderboards.',     4500, 12),
  ('frame_gold',          'frame',      'Golden Scholar Ring',  'Prestigious golden ring for top library scholars.',             8000, 13),
  ('frame_mythic',        'frame',      'Solar Crown Mythic',   'Rare amber-rose-violet mythic ring for leaderboard legends.',  15000, 14),

  -- Profile Title Tags
  ('title_book_ninja',    'title',      'Book Ninja',           'Show the "Book Ninja" tag next to your name.',                  1000, 20),
  ('title_quiz_champ',    'title',      'Quiz Champion',        'Show the "Quiz Champion" tag next to your name.',               2000, 21),
  ('title_ai_explorer',   'title',      'AI Explorer',          'Show the "AI Explorer" tag next to your name.',                 3200, 22),
  ('title_night_owl',     'title',      'Night Owl Reader',     'Show the "Night Owl" tag next to your name.',                   4000, 23),
  ('title_royalty',       'title',      'Reading Royalty',      'Show the "Reading Royalty" tag next to your name.',             7500, 24),
  ('title_legend',        'title',      'Library Legend',       'Prestigious title for dedicated KV Sulur scholars.',           12000, 25),
  ('title_grandmaster',   'title',      'Grandmaster Scholar',  'Ultimate prestige title for elite readers.',                   20000, 26),

  -- Nameplate Color Styles
  ('name_ocean',          'name_style', 'Ocean Blue Name',      'Highlight your leaderboard name in crisp ocean blue.',          1800, 30),
  ('name_emerald',        'name_style', 'Emerald Sage Name',    'Highlight your leaderboard name in vibrant emerald.',           2800, 31),
  ('name_violet',         'name_style', 'Royal Violet Name',    'Highlight your leaderboard name in royal indigo-violet.',       5000, 32),
  ('name_gold',           'name_style', 'Champion Gold Name',   'Shimmering amber-gold nameplate for top scholars.',            10000, 33)
ON CONFLICT (key) DO UPDATE SET
  category = EXCLUDED.category,
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  cost_xp = EXCLUDED.cost_xp,
  sort_order = EXCLUDED.sort_order;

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
  v_items jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0), active_frame, active_title, active_name_style
  INTO v_points, v_freezes, v_frame, v_title, v_name_style
  FROM public.profiles WHERE id = v_user;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'key', i.key,
      'category', i.category,
      'name', i.name,
      'description', i.description,
      'cost_xp', i.cost_xp,
      'owned', CASE
        WHEN i.category = 'perk' THEN false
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
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || v_user::text, 301));

  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Item not found.');
  END IF;

  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0)
  INTO v_points, v_freezes
  FROM public.profiles WHERE id = v_user FOR UPDATE;

  IF v_points < v_item.cost_xp THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP! Need ' || v_item.cost_xp || ' XP.');
  END IF;

  IF v_item.category = 'perk' AND v_item.key = 'streak_freeze' THEN
    IF v_freezes >= 2 THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You already hold the maximum of 2 Streak Freezes.');
    END IF;
    UPDATE public.profiles
    SET points = points - v_item.cost_xp,
        streak_freezes = streak_freezes + 1
    WHERE id = v_user;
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

CREATE OR REPLACE FUNCTION public.equip_xp_cosmetic(p_item_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_item public.xp_shop_items%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key AND category IN ('frame', 'title', 'name_style');
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'error', 'Invalid cosmetic item.'); END IF;

  IF NOT EXISTS (SELECT 1 FROM public.user_xp_purchases WHERE user_id = v_user AND item_key = p_item_key) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Purchase this item first.');
  END IF;

  UPDATE public.profiles
  SET active_frame = CASE
        WHEN v_item.category = 'frame' THEN CASE WHEN active_frame = p_item_key THEN NULL ELSE p_item_key END
        ELSE active_frame
      END,
      active_title = CASE
        WHEN v_item.category = 'title' THEN CASE WHEN active_title = p_item_key THEN NULL ELSE p_item_key END
        ELSE active_title
      END,
      active_name_style = CASE
        WHEN v_item.category = 'name_style' THEN CASE WHEN active_name_style = p_item_key THEN NULL ELSE p_item_key END
        ELSE active_name_style
      END
  WHERE id = v_user;

  RETURN jsonb_build_object('ok', true, 'toggled', p_item_key);
END;
$$;

REVOKE ALL ON FUNCTION public.equip_xp_cosmetic(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.equip_xp_cosmetic(text) TO authenticated;

-- Fast batch RPC used by SchoolLeaderboard to display purchased rings, titles & name styles
CREATE OR REPLACE FUNCTION public.get_profiles_cosmetics(p_user_ids uuid[])
RETURNS TABLE(
  id uuid,
  active_frame text,
  active_title text,
  active_name_style text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.active_frame, p.active_title, p.active_name_style
  FROM public.profiles p
  WHERE p.id = ANY(p_user_ids);
$$;

REVOKE ALL ON FUNCTION public.get_profiles_cosmetics(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profiles_cosmetics(uuid[]) TO authenticated;
