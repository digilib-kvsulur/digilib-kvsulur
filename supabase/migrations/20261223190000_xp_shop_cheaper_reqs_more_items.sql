-- Lower XP Shop prices to be student-friendly, add server-enforced unlock requirements,
-- and expand the shop with more Avatar Rings, Title Tags, and Name Colors.

ALTER TABLE public.xp_shop_items
  ADD COLUMN IF NOT EXISTS req_type text NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS req_value integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS req_label text;

ALTER TABLE public.xp_shop_items
  DROP CONSTRAINT IF EXISTS xp_shop_items_req_type_check;
ALTER TABLE public.xp_shop_items
  ADD CONSTRAINT xp_shop_items_req_type_check
  CHECK (req_type IN ('none', 'quizzes', 'books', 'reviews', 'streak', 'chapters'));

INSERT INTO public.xp_shop_items (key, category, name, description, cost_xp, sort_order, req_type, req_value, req_label) VALUES
  -- Perks
  ('streak_freeze',        'perk',       'Streak Freeze',         'Protects your streak if you miss 1 day (max 2 held).',           600,  1, 'streak',   2, '2-day streak'),

  -- Avatar Rings / Frames (affordable & progressive)
  ('frame_mint',           'frame',      'Mint Breeze Ring',      'Fresh mint border for new readers.',                              250, 10, 'none',     0, NULL),
  ('frame_emerald',        'frame',      'Emerald Forest Ring',   'Crisp emerald ring around your avatar on leaderboards.',          450, 11, 'books',    1, '1 book issued'),
  ('frame_sky',            'frame',      'Sky Pulse Ring',        'Bright sky-cyan ring for active quiz takers.',                    800, 12, 'quizzes',  2, '2 quizzes done'),
  ('frame_sunset',         'frame',      'Sunset Glow Ring',      'Warm coral-amber ring for passionate reviewers.',                1200, 13, 'reviews',  1, '1 book review'),
  ('frame_cosmic',         'frame',      'Cosmic Indigo Glow',    'Glowing indigo-violet frame on dashboards & leaderboards.',      1800, 14, 'quizzes',  5, '5 quizzes done'),
  ('frame_ruby',           'frame',      'Ruby Spark Ring',       'Vibrant crimson-rose ring for unstoppable streaks.',             2400, 15, 'streak',   5, '5-day streak'),
  ('frame_gold',           'frame',      'Golden Scholar Ring',   'Prestigious golden ring for top library scholars.',              3500, 16, 'books',    3, '3 books issued'),
  ('frame_mythic',         'frame',      'Solar Crown Mythic',    'Rare mythic ring for true KV Sulur leaderboard legends.',        6000, 17, 'quizzes', 10, '10 quizzes done'),

  -- Profile Title Tags
  ('title_curious',        'title',      'Curious Mind',          'Show the "Curious Mind" tag next to your name.',                  200, 20, 'none',     0, NULL),
  ('title_book_ninja',     'title',      'Book Ninja',            'Show the "Book Ninja" tag next to your name.',                    400, 21, 'books',    1, '1 book issued'),
  ('title_quiz_champ',     'title',      'Quiz Champion',         'Show the "Quiz Champion" tag next to your name.',                 750, 22, 'quizzes',  3, '3 quizzes done'),
  ('title_story_lover',    'title',      'Story Critic',          'Show the "Story Critic" tag next to your name.',                  900, 23, 'reviews',  1, '1 book review'),
  ('title_ai_explorer',    'title',      'AI Explorer',           'Show the "AI Explorer" tag next to your name.',                  1200, 24, 'chapters', 1, '1 chapter studied'),
  ('title_night_owl',      'title',      'Night Owl Reader',      'Show the "Night Owl" tag next to your name.',                    1500, 25, 'streak',   4, '4-day streak'),
  ('title_page_turner',    'title',      'Page Turner',           'Show the "Page Turner" tag next to your name.',                  2000, 26, 'books',    2, '2 books issued'),
  ('title_royalty',        'title',      'Reading Royalty',       'Show the "Reading Royalty" tag next to your name.',              3000, 27, 'quizzes',  7, '7 quizzes done'),
  ('title_legend',         'title',      'Library Legend',        'Prestigious title for dedicated KV Sulur scholars.',             4500, 28, 'streak',   7, '7-day streak'),
  ('title_grandmaster',    'title',      'Grandmaster Scholar',   'Ultimate prestige title for elite readers.',                     6500, 29, 'quizzes', 12, '12 quizzes done'),

  -- Nameplate Color Styles
  ('name_teal',            'name_style', 'Teal Wave Name',        'Highlight your leaderboard name in cool teal.',                   350, 30, 'none',     0, NULL),
  ('name_ocean',           'name_style', 'Ocean Blue Name',       'Highlight your leaderboard name in crisp ocean blue.',            700, 31, 'quizzes',  1, '1 quiz done'),
  ('name_emerald',         'name_style', 'Emerald Sage Name',     'Highlight your leaderboard name in vibrant emerald.',            1100, 32, 'books',    1, '1 book issued'),
  ('name_berry',           'name_style', 'Berry Rush Name',       'Highlight your leaderboard name in vivid pink-rose.',            1600, 33, 'reviews',  1, '1 book review'),
  ('name_violet',          'name_style', 'Royal Violet Name',     'Highlight your leaderboard name in royal indigo-violet.',        2200, 34, 'quizzes',  4, '4 quizzes done'),
  ('name_gold',            'name_style', 'Champion Gold Name',    'Shimmering amber-gold nameplate for top scholars.',              4000, 35, 'streak',   5, '5-day streak')
ON CONFLICT (key) DO UPDATE SET
  category = EXCLUDED.category,
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  cost_xp = EXCLUDED.cost_xp,
  sort_order = EXCLUDED.sort_order,
  req_type = EXCLUDED.req_type,
  req_value = EXCLUDED.req_value,
  req_label = EXCLUDED.req_label;

-- Helper returning caller's verified activity counts for shop requirements
CREATE OR REPLACE FUNCTION public._xp_shop_user_stats(p_user uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quizzes int := 0;
  v_books int := 0;
  v_reviews int := 0;
  v_chapters int := 0;
  v_streak int := 0;
BEGIN
  IF to_regclass('public.quiz_results') IS NOT NULL THEN
    SELECT count(*)::int INTO v_quizzes FROM public.quiz_results WHERE user_id = p_user;
  END IF;
  IF to_regclass('public.book_issues') IS NOT NULL THEN
    SELECT count(*)::int INTO v_books FROM public.book_issues WHERE user_id = p_user;
  END IF;
  IF to_regclass('public.book_reviews') IS NOT NULL THEN
    SELECT count(*)::int INTO v_reviews FROM public.book_reviews WHERE user_id = p_user;
  END IF;
  IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
    SELECT count(*)::int INTO v_chapters FROM public.study_chapter_progress WHERE user_id = p_user;
  END IF;
  SELECT COALESCE(GREATEST(current_streak, longest_streak), 0)::int INTO v_streak
  FROM public.profiles WHERE id = p_user;

  RETURN jsonb_build_object(
    'quizzes', v_quizzes,
    'books', v_books,
    'reviews', v_reviews,
    'chapters', v_chapters,
    'streak', v_streak
  );
EXCEPTION WHEN undefined_column THEN
  RETURN jsonb_build_object(
    'quizzes', v_quizzes,
    'books', v_books,
    'reviews', v_reviews,
    'chapters', v_chapters,
    'streak', 0
  );
END;
$$;

REVOKE ALL ON FUNCTION public._xp_shop_user_stats(uuid) FROM PUBLIC, anon, authenticated;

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
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0), active_frame, active_title, active_name_style
  INTO v_points, v_freezes, v_frame, v_title, v_name_style
  FROM public.profiles WHERE id = v_user;

  v_stats := public._xp_shop_user_stats(v_user);

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'key', i.key,
      'category', i.category,
      'name', i.name,
      'description', i.description,
      'cost_xp', i.cost_xp,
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
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || v_user::text, 301));

  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Item not found.');
  END IF;

  -- Enforce unlock requirement server-side
  IF v_item.req_type <> 'none' AND v_item.req_value > 0 THEN
    v_stats := public._xp_shop_user_stats(v_user);
    v_current_req := COALESCE((v_stats->>v_item.req_type)::int, 0);
    IF v_current_req < v_item.req_value THEN
      RETURN jsonb_build_object(
        'ok', false,
        'error', 'Requirement not met: need ' || COALESCE(v_item.req_label, v_item.req_value || ' ' || v_item.req_type) || ' (' || v_current_req || '/' || v_item.req_value || ').'
      );
    END IF;
  END IF;

  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0)
  INTO v_points, v_freezes
  FROM public.profiles WHERE id = v_user FOR UPDATE;

  IF v_points < v_item.cost_xp THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP! Need ' || v_item.cost_xp || ' XP.');
  END IF;

  PERFORM set_config('app.points_reason', 'XP Shop: Bought ' || v_item.name, true);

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
