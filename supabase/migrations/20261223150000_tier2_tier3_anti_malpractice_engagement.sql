-- Tier 2 & 3 Student Engagement with STRICT Anti-Malpractice Protections:
-- 1. Peer Book Review Emoji Reactions (no self-likes, 1 reaction/user/review/emoji, max +15 XP/day author cap)
-- 2. Monthly Reading Passport (server-verified stamps from real study/quiz/borrow activity, 1 bonus/month)
-- 3. 7-Day Verified Reading Duels (server-counted activity only, max 2 active duels, single atomic payout)
-- 4. XP Shop & Streak Freezes (advisory-locked atomic spend, max 2 streak freezes held, non-refundable cosmetics)

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Book Review Emoji Reactions + Anti-Farming Daily Cap
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.book_review_reactions (
  review_id uuid NOT NULL REFERENCES public.book_reviews(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  emoji text NOT NULL CHECK (emoji IN ('heart', 'fire', 'book')),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (review_id, user_id, emoji)
);

CREATE INDEX IF NOT EXISTS idx_book_review_reactions_review
  ON public.book_review_reactions (review_id);

ALTER TABLE public.book_review_reactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS book_review_reactions_read_auth ON public.book_review_reactions;
CREATE POLICY book_review_reactions_read_auth
  ON public.book_review_reactions FOR SELECT TO authenticated
  USING (true);

REVOKE ALL ON TABLE public.book_review_reactions FROM anon, authenticated;
GRANT SELECT ON public.book_review_reactions TO authenticated;

-- Daily ledger to strictly cap XP earned from reactions received (prevents friend-circle XP farming)
CREATE TABLE IF NOT EXISTS public.review_reaction_xp_ledger (
  author_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  xp_date date NOT NULL,
  xp_awarded integer NOT NULL DEFAULT 0 CHECK (xp_awarded >= 0 AND xp_awarded <= 15),
  PRIMARY KEY (author_id, xp_date)
);

ALTER TABLE public.review_reaction_xp_ledger ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.review_reaction_xp_ledger FROM anon, authenticated;

-- Optional mood tag on book_reviews
ALTER TABLE public.book_reviews
  ADD COLUMN IF NOT EXISTS mood_tag text;

CREATE OR REPLACE FUNCTION public.toggle_book_review_reaction(
  p_review_id uuid,
  p_emoji text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_author uuid;
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_exists boolean;
  v_already_awarded_pair boolean := false;
  v_current_daily_xp integer := 0;
  v_bonus integer := 0;
  v_inserted integer := 0;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF p_emoji NOT IN ('heart', 'fire', 'book') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Invalid reaction.');
  END IF;

  SELECT user_id INTO v_author FROM public.book_reviews WHERE id = p_review_id;
  IF v_author IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Review not found.');
  END IF;

  -- Anti-malpractice: cannot react to your own review
  IF v_author = v_user THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You cannot react to your own review.');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_review_id::text || ':' || v_user::text, 101));

  SELECT EXISTS (
    SELECT 1 FROM public.book_review_reactions
    WHERE review_id = p_review_id AND user_id = v_user AND emoji = p_emoji
  ) INTO v_exists;

  IF v_exists THEN
    -- Removing a reaction does not touch XP (prevents toggle farming)
    DELETE FROM public.book_review_reactions
    WHERE review_id = p_review_id AND user_id = v_user AND emoji = p_emoji;
    RETURN jsonb_build_object('ok', true, 'action', 'removed', 'emoji', p_emoji);
  END IF;

  -- Check if this user already reacted to this review with any OTHER emoji (only first reaction ever grants XP)
  SELECT EXISTS (
    SELECT 1 FROM public.book_review_reactions
    WHERE review_id = p_review_id AND user_id = v_user
  ) INTO v_already_awarded_pair;

  INSERT INTO public.book_review_reactions (review_id, user_id, emoji)
  VALUES (p_review_id, v_user, p_emoji)
  ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  IF v_inserted > 0 AND NOT v_already_awarded_pair THEN
    PERFORM pg_advisory_xact_lock(hashtextextended('rxp:' || v_author::text || ':' || v_today::text, 102));
    SELECT COALESCE(xp_awarded, 0) INTO v_current_daily_xp
    FROM public.review_reaction_xp_ledger
    WHERE author_id = v_author AND xp_date = v_today;

    -- Hard daily cap: +15 XP/day max from reactions (+3 XP per unique classmate)
    IF COALESCE(v_current_daily_xp, 0) < 15 THEN
      v_bonus := LEAST(3, 15 - COALESCE(v_current_daily_xp, 0));
      INSERT INTO public.review_reaction_xp_ledger (author_id, xp_date, xp_awarded)
      VALUES (v_author, v_today, v_bonus)
      ON CONFLICT (author_id, xp_date)
      DO UPDATE SET xp_awarded = public.review_reaction_xp_ledger.xp_awarded + v_bonus;

      UPDATE public.profiles SET points = COALESCE(points, 0) + v_bonus WHERE id = v_author;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok', true, 'action', 'added', 'emoji', p_emoji, 'author_xp_awarded', v_bonus);
END;
$$;

REVOKE ALL ON FUNCTION public.toggle_book_review_reaction(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_book_review_reaction(uuid, text) TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Monthly Reading Passport (100% server-verified stamps)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.reading_passport_claims (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  season_key text NOT NULL, -- e.g. '2026-12'
  xp_awarded integer NOT NULL DEFAULT 50 CHECK (xp_awarded = 50),
  claimed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, season_key)
);

ALTER TABLE public.reading_passport_claims ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS reading_passport_claims_read_own ON public.reading_passport_claims;
CREATE POLICY reading_passport_claims_read_own
  ON public.reading_passport_claims FOR SELECT TO authenticated
  USING (user_id = auth.uid());

REVOKE ALL ON TABLE public.reading_passport_claims FROM anon, authenticated;
GRANT SELECT ON public.reading_passport_claims TO authenticated;

CREATE OR REPLACE FUNCTION public.reading_passport_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_now_ist date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_season text := to_char(v_now_ist, 'YYYY-MM');
  v_month_start timestamptz := (date_trunc('month', v_now_ist)::date::text || ' 00:00:00+05:30')::timestamptz;
  v_month_end timestamptz := v_month_start + interval '1 month';
  v_stamps jsonb := '[]'::jsonb;
  v_study_count int := 0;
  v_quiz_count int := 0;
  v_book_count int := 0;
  v_review_count int := 0;
  v_guess_count int := 0;
  v_earned int := 0;
  v_claimed boolean := false;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.study_chapter_progress WHERE user_id = $1 AND updated_at >= $2 AND updated_at < $3'
      INTO v_study_count USING v_user, v_month_start, v_month_end;
  END IF;

  IF to_regclass('public.quiz_results') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.quiz_results WHERE user_id = $1 AND created_at >= $2 AND created_at < $3'
      INTO v_quiz_count USING v_user, v_month_start, v_month_end;
  END IF;

  IF to_regclass('public.issued_books') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.issued_books WHERE user_id = $1 AND issued_date >= $2 AND issued_date < $3'
      INTO v_book_count USING v_user, v_month_start, v_month_end;
  END IF;

  IF to_regclass('public.book_reviews') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.book_reviews WHERE user_id = $1 AND created_at >= $2 AND created_at < $3'
      INTO v_review_count USING v_user, v_month_start, v_month_end;
  END IF;

  IF to_regclass('public.guess_the_book_attempts') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.guess_the_book_attempts WHERE user_id = $1 AND puzzle_date >= $2::date AND puzzle_date < $3::date'
      INTO v_guess_count USING v_user, date_trunc('month', v_now_ist)::date, (date_trunc('month', v_now_ist) + interval '1 month')::date;
  END IF;

  IF v_study_count >= 2 THEN v_earned := v_earned + 1; END IF;
  IF v_quiz_count >= 3 THEN v_earned := v_earned + 1; END IF;
  IF v_book_count >= 1 THEN v_earned := v_earned + 1; END IF;
  IF v_review_count >= 1 THEN v_earned := v_earned + 1; END IF;
  IF v_guess_count >= 3 THEN v_earned := v_earned + 1; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.reading_passport_claims WHERE user_id = v_user AND season_key = v_season
  ) INTO v_claimed;

  v_stamps := jsonb_build_array(
    jsonb_build_object('key', 'scholar',  'label', 'Scholar',     'desc', 'Study 2 chapters',     'current', v_study_count,  'target', 2, 'earned', v_study_count >= 2),
    jsonb_build_object('key', 'quizzer',  'label', 'Quiz Ace',    'desc', 'Finish 3 quizzes',     'current', v_quiz_count,   'target', 3, 'earned', v_quiz_count >= 3),
    jsonb_build_object('key', 'reader',   'label', 'Bookworm',    'desc', 'Borrow 1 book',        'current', v_book_count,   'target', 1, 'earned', v_book_count >= 1),
    jsonb_build_object('key', 'critic',   'label', 'Book Critic', 'desc', 'Write 1 book review',  'current', v_review_count, 'target', 1, 'earned', v_review_count >= 1),
    jsonb_build_object('key', 'detective','label', 'Clue Master', 'desc', 'Play Guess the Book 3×','current', v_guess_count, 'target', 3, 'earned', v_guess_count >= 3)
  );

  RETURN jsonb_build_object(
    'season_key', v_season,
    'season_label', to_char(v_now_ist, 'FMMonth YYYY'),
    'stamps', v_stamps,
    'earned_count', v_earned,
    'total_stamps', 5,
    'bonus_xp', 50,
    'bonus_ready', (v_earned >= 4 AND NOT v_claimed),
    'bonus_claimed', v_claimed
  );
END;
$$;

REVOKE ALL ON FUNCTION public.reading_passport_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reading_passport_status() TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_passport_bonus()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_status jsonb;
  v_season text;
  v_inserted integer := 0;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  v_status := public.reading_passport_status();
  v_season := v_status->>'season_key';

  PERFORM pg_advisory_xact_lock(hashtextextended('passport:' || v_user::text || ':' || v_season, 201));

  IF COALESCE((v_status->>'bonus_claimed')::boolean, false) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Monthly Passport bonus already claimed.');
  END IF;
  IF COALESCE((v_status->>'earned_count')::int, 0) < 4 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Earn at least 4 stamps this month to unlock the +50 XP bonus.');
  END IF;

  INSERT INTO public.reading_passport_claims (user_id, season_key, xp_awarded)
  VALUES (v_user, v_season, 50)
  ON CONFLICT (user_id, season_key) DO NOTHING;
  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  IF v_inserted = 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Monthly Passport bonus already claimed.');
  END IF;

  UPDATE public.profiles SET points = COALESCE(points, 0) + 50 WHERE id = v_user;
  RETURN jsonb_build_object('ok', true, 'xp_awarded', 50, 'season_key', v_season);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_passport_bonus() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_passport_bonus() TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. XP Shop & Streak Freeze (Strict anti-malpractice atomic spend)
-- ─────────────────────────────────────────────────────────────────────────────
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS streak_freezes integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS active_frame text,
  ADD COLUMN IF NOT EXISTS active_title text;

CREATE TABLE IF NOT EXISTS public.xp_shop_items (
  key text PRIMARY KEY,
  category text NOT NULL CHECK (category IN ('perk', 'frame', 'title')),
  name text NOT NULL,
  description text NOT NULL,
  cost_xp integer NOT NULL CHECK (cost_xp > 0),
  sort_order integer NOT NULL DEFAULT 0
);

ALTER TABLE public.xp_shop_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS xp_shop_items_read_auth ON public.xp_shop_items;
CREATE POLICY xp_shop_items_read_auth ON public.xp_shop_items FOR SELECT TO authenticated USING (true);
REVOKE ALL ON TABLE public.xp_shop_items FROM anon, authenticated;
GRANT SELECT ON TABLE public.xp_shop_items TO authenticated;

INSERT INTO public.xp_shop_items (key, category, name, description, cost_xp, sort_order) VALUES
  ('streak_freeze',    'perk',  'Streak Freeze',       'Protects your reading streak if you miss 1 day (max 2 held).', 250, 1),
  ('frame_gold',       'frame', 'Golden Scholar Ring', 'Prestigious gold border around your profile avatar.',          300, 10),
  ('frame_cosmic',     'frame', 'Cosmic Indigo Glow',  'Glowing indigo-violet frame on dashboards & leaderboards.',    200, 11),
  ('frame_emerald',    'frame', 'Emerald Forest Ring', 'Crisp emerald frame for consistent readers.',                  150, 12),
  ('title_book_ninja', 'title', 'Book Ninja',          'Display the "Book Ninja" tag on your profile.',                150, 20),
  ('title_quiz_champ', 'title', 'Quiz Champion',       'Display the "Quiz Champion" tag on your profile.',             200, 21),
  ('title_ai_explorer','title', 'AI Explorer',         'Display the "AI Explorer" tag on your profile.',               250, 22),
  ('title_legend',     'title', 'Library Legend',      'Prestigious title for dedicated KV Sulur scholars.',           400, 23)
ON CONFLICT (key) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.user_xp_purchases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  item_key text NOT NULL REFERENCES public.xp_shop_items(key) ON DELETE CASCADE,
  cost_xp integer NOT NULL,
  purchased_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_user_xp_purchases_user ON public.user_xp_purchases (user_id, item_key);
ALTER TABLE public.user_xp_purchases ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS user_xp_purchases_read_own ON public.user_xp_purchases;
CREATE POLICY user_xp_purchases_read_own ON public.user_xp_purchases FOR SELECT TO authenticated USING (user_id = auth.uid());
REVOKE ALL ON TABLE public.user_xp_purchases FROM anon, authenticated;
GRANT SELECT ON TABLE public.user_xp_purchases TO authenticated;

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
  v_items jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT COALESCE(points, 0), COALESCE(streak_freezes, 0), active_frame, active_title
  INTO v_points, v_freezes, v_frame, v_title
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
      'equipped', (i.key = v_frame OR i.key = v_title)
    ) ORDER BY i.sort_order
  ), '[]'::jsonb)
  INTO v_items
  FROM public.xp_shop_items i;

  RETURN jsonb_build_object(
    'points', v_points,
    'streak_freezes', v_freezes,
    'active_frame', v_frame,
    'active_title', v_title,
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
        active_title = CASE WHEN v_item.category = 'title' THEN v_item.key ELSE active_title END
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
  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key AND category IN ('frame', 'title');
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'error', 'Invalid cosmetic item.'); END IF;

  IF NOT EXISTS (SELECT 1 FROM public.user_xp_purchases WHERE user_id = v_user AND item_key = p_item_key) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Purchase this item first.');
  END IF;

  UPDATE public.profiles
  SET active_frame = CASE WHEN v_item.category = 'frame' THEN v_item.key ELSE active_frame END,
      active_title = CASE WHEN v_item.category = 'title' THEN v_item.key ELSE active_title END
  WHERE id = v_user;

  RETURN jsonb_build_object('ok', true, 'equipped', p_item_key);
END;
$$;

REVOKE ALL ON FUNCTION public.equip_xp_cosmetic(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.equip_xp_cosmetic(text) TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. 7-Day Verified Reading Duels (server-counted activity only, anti-farming)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.reading_duels (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  challenger_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  opponent_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'completed', 'declined')),
  starts_at timestamptz,
  ends_at timestamptz,
  winner_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  awarded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (challenger_id <> opponent_id)
);

CREATE INDEX IF NOT EXISTS idx_reading_duels_users ON public.reading_duels (challenger_id, opponent_id, status);
ALTER TABLE public.reading_duels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS reading_duels_read_participant ON public.reading_duels;
CREATE POLICY reading_duels_read_participant
  ON public.reading_duels FOR SELECT TO authenticated
  USING (challenger_id = auth.uid() OR opponent_id = auth.uid());
REVOKE ALL ON TABLE public.reading_duels FROM anon, authenticated;
GRANT SELECT ON TABLE public.reading_duels TO authenticated;

CREATE OR REPLACE FUNCTION public._duel_score(p_user uuid, p_start timestamptz, p_end timestamptz)
RETURNS integer
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quizzes int := 0;
  v_chapters int := 0;
  v_books int := 0;
BEGIN
  IF to_regclass('public.quiz_results') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.quiz_results WHERE user_id = $1 AND created_at >= $2 AND created_at <= $3'
      INTO v_quizzes USING p_user, p_start, p_end;
  END IF;
  IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.study_chapter_progress WHERE user_id = $1 AND updated_at >= $2 AND updated_at <= $3'
      INTO v_chapters USING p_user, p_start, p_end;
  END IF;
  IF to_regclass('public.issued_books') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM public.issued_books WHERE user_id = $1 AND issued_date >= $2 AND issued_date <= $3'
      INTO v_books USING p_user, p_start, p_end;
  END IF;
  RETURN COALESCE(v_quizzes, 0) + COALESCE(v_chapters, 0) + (COALESCE(v_books, 0) * 2);
END;
$$;

REVOKE ALL ON FUNCTION public._duel_score(uuid, timestamptz, timestamptz) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.create_reading_duel(p_opponent_admission text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_opp uuid;
  v_active_count int;
  v_duel_id uuid;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF COALESCE(trim(p_opponent_admission), '') = '' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Enter a classmate''s admission number.');
  END IF;

  SELECT id INTO v_opp FROM public.profiles
  WHERE admission_number = trim(p_opponent_admission) AND role = 'student' LIMIT 1;
  IF v_opp IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'No student found with that admission number.');
  END IF;
  IF v_opp = v_user THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You cannot challenge yourself.');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('duel:' || v_user::text, 401));

  SELECT count(*) INTO v_active_count FROM public.reading_duels
  WHERE status IN ('pending', 'active') AND (challenger_id = v_user OR opponent_id = v_user);
  IF v_active_count >= 2 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You can only have up to 2 active/pending duels at once.');
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.reading_duels
    WHERE status IN ('pending', 'active')
      AND ((challenger_id = v_user AND opponent_id = v_opp) OR (challenger_id = v_opp AND opponent_id = v_user))
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You already have an active duel with this classmate.');
  END IF;

  INSERT INTO public.reading_duels (challenger_id, opponent_id, status)
  VALUES (v_user, v_opp, 'pending')
  RETURNING id INTO v_duel_id;

  RETURN jsonb_build_object('ok', true, 'duel_id', v_duel_id);
END;
$$;

REVOKE ALL ON FUNCTION public.create_reading_duel(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_reading_duel(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.respond_reading_duel(p_duel_id uuid, p_accept boolean)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_duel public.reading_duels%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_duel FROM public.reading_duels WHERE id = p_duel_id FOR UPDATE;
  IF NOT FOUND OR v_duel.opponent_id <> v_user OR v_duel.status <> 'pending' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Duel invite is no longer available.');
  END IF;

  IF p_accept THEN
    UPDATE public.reading_duels
    SET status = 'active', starts_at = now(), ends_at = now() + interval '7 days'
    WHERE id = p_duel_id;
  ELSE
    UPDATE public.reading_duels SET status = 'declined' WHERE id = p_duel_id;
  END IF;
  RETURN jsonb_build_object('ok', true, 'status', CASE WHEN p_accept THEN 'active' ELSE 'declined' END);
END;
$$;

REVOKE ALL ON FUNCTION public.respond_reading_duel(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_reading_duel(uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_reading_duels()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_duel record;
  v_my_score int;
  v_opp_score int;
  v_result jsonb := '[]'::jsonb;
  v_winner uuid;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  FOR v_duel IN
    SELECT d.*,
           c.first_name AS c_name, c.student_class AS c_class,
           o.first_name AS o_name, o.student_class AS o_class
    FROM public.reading_duels d
    JOIN public.profiles c ON c.id = d.challenger_id
    JOIN public.profiles o ON o.id = d.opponent_id
    WHERE (d.challenger_id = v_user OR d.opponent_id = v_user)
      AND d.status IN ('pending', 'active', 'completed')
    ORDER BY d.created_at DESC
    LIMIT 6
  LOOP
    v_my_score := 0;
    v_opp_score := 0;
    IF v_duel.status IN ('active', 'completed') AND v_duel.starts_at IS NOT NULL THEN
      IF v_duel.challenger_id = v_user THEN
        v_my_score  := public._duel_score(v_duel.challenger_id, v_duel.starts_at, LEAST(now(), v_duel.ends_at));
        v_opp_score := public._duel_score(v_duel.opponent_id,   v_duel.starts_at, LEAST(now(), v_duel.ends_at));
      ELSE
        v_my_score  := public._duel_score(v_duel.opponent_id,   v_duel.starts_at, LEAST(now(), v_duel.ends_at));
        v_opp_score := public._duel_score(v_duel.challenger_id, v_duel.starts_at, LEAST(now(), v_duel.ends_at));
      END IF;

      -- Auto-settle once after 7 days (atomic guard: awarded_at IS NULL)
      IF v_duel.status = 'active' AND now() >= v_duel.ends_at AND v_duel.awarded_at IS NULL THEN
        PERFORM pg_advisory_xact_lock(hashtextextended('duel_settle:' || v_duel.id::text, 402));
        IF v_my_score > v_opp_score THEN
          v_winner := v_user;
        ELSIF v_opp_score > v_my_score THEN
          v_winner := CASE WHEN v_duel.challenger_id = v_user THEN v_duel.opponent_id ELSE v_duel.challenger_id END;
        ELSE
          v_winner := NULL;
        END IF;

        UPDATE public.reading_duels
        SET status = 'completed', winner_id = v_winner, awarded_at = now()
        WHERE id = v_duel.id AND awarded_at IS NULL;

        IF FOUND AND v_winner IS NOT NULL AND (v_my_score + v_opp_score) > 0 THEN
          UPDATE public.profiles SET points = COALESCE(points, 0) + 30 WHERE id = v_winner;
        END IF;
      END IF;
    END IF;

    v_result := v_result || jsonb_build_object(
      'id', v_duel.id,
      'status', v_duel.status,
      'is_challenger', (v_duel.challenger_id = v_user),
      'opponent_name', CASE WHEN v_duel.challenger_id = v_user THEN v_duel.o_name ELSE v_duel.c_name END,
      'opponent_class', CASE WHEN v_duel.challenger_id = v_user THEN v_duel.o_class ELSE v_duel.c_class END,
      'my_score', v_my_score,
      'opponent_score', v_opp_score,
      'ends_at', v_duel.ends_at,
      'you_won', (v_duel.winner_id = v_user),
      'winner_id', v_duel.winner_id
    );
  END LOOP;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.list_reading_duels() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_reading_duels() TO authenticated;
