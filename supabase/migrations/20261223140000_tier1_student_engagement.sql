-- Tier 1 Student Engagement Features:
-- 1. Server-verified 3-Task Daily Missions + Mystery Chest (anti-spam, advisory locked)
-- 2. Inter-House Reading & XP Wars (Classes 6–10 only: A=Layam/White, B=Ragam/Red, C=Thalam/Blue, D=Bhavam/Green, E=Swaram/Yellow)
-- 3. Daily "Guess the Book" mini-widget (1 attempt/day, server-graded, +10 XP)

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Daily Mission Claims
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.daily_mission_claims (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  mission_date date NOT NULL,
  mission_key text NOT NULL CHECK (mission_key IN ('study_or_bookmark', 'quiz_or_arcade', 'review_or_request', 'daily_chest')),
  xp_awarded integer NOT NULL CHECK (xp_awarded >= 0),
  claimed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, mission_date, mission_key)
);

ALTER TABLE public.daily_mission_claims ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS daily_mission_claims_read_own ON public.daily_mission_claims;
CREATE POLICY daily_mission_claims_read_own
  ON public.daily_mission_claims
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

REVOKE ALL ON public.daily_mission_claims FROM anon, authenticated;
GRANT SELECT ON public.daily_mission_claims TO authenticated;

-- Helper: check if caller has verified evidence for a given mission key today (IST)
CREATE OR REPLACE FUNCTION public._verify_daily_mission_evidence(
  p_user uuid,
  p_date date,
  p_mission_key text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_start timestamptz := (p_date::text || ' 00:00:00+05:30')::timestamptz;
  v_end   timestamptz := v_start + interval '1 day';
  v_found boolean := false;
BEGIN
  IF p_mission_key = 'study_or_bookmark' THEN
    IF to_regclass('public.study_resource_bookmarks') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.study_resource_bookmarks WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.study_chapter_progress WHERE user_id = $1 AND updated_at >= $2 AND updated_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.wishlist') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.wishlist WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    RETURN false;

  ELSIF p_mission_key = 'quiz_or_arcade' THEN
    IF to_regclass('public.quiz_results') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.quiz_results WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.quiz_attempts') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.quiz_attempts WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.game_scores') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.game_scores WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.game_plays') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.game_plays WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    RETURN false;

  ELSIF p_mission_key = 'review_or_request' THEN
    IF to_regclass('public.book_reviews') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.book_reviews WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.issue_requests') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.issue_requests WHERE user_id = $1 AND created_at >= $2 AND created_at < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.issued_books') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.issued_books WHERE user_id = $1 AND issued_date >= $2 AND issued_date < $3)'
        INTO v_found USING p_user, v_start, v_end;
      IF v_found THEN RETURN true; END IF;
    END IF;
    IF to_regclass('public.guess_the_book_attempts') IS NOT NULL THEN
      EXECUTE 'SELECT EXISTS (SELECT 1 FROM public.guess_the_book_attempts WHERE user_id = $1 AND puzzle_date = $2)'
        INTO v_found USING p_user, p_date;
      IF v_found THEN RETURN true; END IF;
    END IF;
    RETURN false;
  END IF;

  RETURN false;
EXCEPTION WHEN undefined_column OR undefined_table THEN
  RETURN false;
END;
$$;

REVOKE ALL ON FUNCTION public._verify_daily_mission_evidence(uuid, date, text) FROM PUBLIC, anon, authenticated;

-- Status RPC
CREATE OR REPLACE FUNCTION public.daily_missions_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_m1_ver boolean;
  v_m2_ver boolean;
  v_m3_ver boolean;
  v_m1_clm boolean;
  v_m2_clm boolean;
  v_m3_clm boolean;
  v_chest_clm boolean;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_m1_ver := public._verify_daily_mission_evidence(v_user, v_today, 'study_or_bookmark');
  v_m2_ver := public._verify_daily_mission_evidence(v_user, v_today, 'quiz_or_arcade');
  v_m3_ver := public._verify_daily_mission_evidence(v_user, v_today, 'review_or_request');

  SELECT EXISTS (SELECT 1 FROM public.daily_mission_claims WHERE user_id = v_user AND mission_date = v_today AND mission_key = 'study_or_bookmark') INTO v_m1_clm;
  SELECT EXISTS (SELECT 1 FROM public.daily_mission_claims WHERE user_id = v_user AND mission_date = v_today AND mission_key = 'quiz_or_arcade') INTO v_m2_clm;
  SELECT EXISTS (SELECT 1 FROM public.daily_mission_claims WHERE user_id = v_user AND mission_date = v_today AND mission_key = 'review_or_request') INTO v_m3_clm;
  SELECT EXISTS (SELECT 1 FROM public.daily_mission_claims WHERE user_id = v_user AND mission_date = v_today AND mission_key = 'daily_chest') INTO v_chest_clm;

  RETURN jsonb_build_object(
    'mission_date', v_today,
    'missions', jsonb_build_array(
      jsonb_build_object(
        'key', 'study_or_bookmark',
        'title', 'Bookmark a book or study a chapter',
        'hint', 'Save any book to wishlist or update progress in Study Hub',
        'xp', 15,
        'verified', v_m1_ver OR v_m1_clm,
        'claimed', v_m1_clm
      ),
      jsonb_build_object(
        'key', 'quiz_or_arcade',
        'title', 'Finish a Quiz or Arcade game',
        'hint', 'Complete any Daily Quiz or Games Corner round',
        'xp', 25,
        'verified', v_m2_ver OR v_m2_clm,
        'claimed', v_m2_clm
      ),
      jsonb_build_object(
        'key', 'review_or_request',
        'title', 'Guess the Book, review, or borrow',
        'hint', 'Play Guess the Book, post a book review, or request a book',
        'xp', 20,
        'verified', v_m3_ver OR v_m3_clm,
        'claimed', v_m3_clm
      )
    ),
    'chest_xp', 40,
    'chest_ready', (v_m1_clm AND v_m2_clm AND v_m3_clm AND NOT v_chest_clm),
    'chest_claimed', v_chest_clm
  );
END;
$$;

REVOKE ALL ON FUNCTION public.daily_missions_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.daily_missions_status() TO authenticated;

-- Atomic Claim RPC (advisory lock + strict server verification + unique PK)
CREATE OR REPLACE FUNCTION public.claim_daily_mission(p_mission_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_xp integer;
  v_verified boolean := false;
  v_inserted integer := 0;
  v_claimed_count integer := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_mission_key NOT IN ('study_or_bookmark', 'quiz_or_arcade', 'review_or_request', 'daily_chest') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Invalid mission key.');
  END IF;

  -- Serialize claims per user per day to eliminate double-click races
  PERFORM pg_advisory_xact_lock(hashtextextended(v_user::text || ':' || v_today::text, 41));

  -- Check if already claimed
  IF EXISTS (
    SELECT 1 FROM public.daily_mission_claims
    WHERE user_id = v_user AND mission_date = v_today AND mission_key = p_mission_key
  ) THEN
    RETURN jsonb_build_object('ok', false, 'already_claimed', true, 'error', 'Already claimed today.');
  END IF;

  IF p_mission_key = 'daily_chest' THEN
    SELECT count(*) INTO v_claimed_count
    FROM public.daily_mission_claims
    WHERE user_id = v_user
      AND mission_date = v_today
      AND mission_key IN ('study_or_bookmark', 'quiz_or_arcade', 'review_or_request');

    IF v_claimed_count < 3 THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Claim all 3 daily missions first to unlock the Mystery Chest.');
    END IF;
    v_xp := 40;
  ELSE
    v_verified := public._verify_daily_mission_evidence(v_user, v_today, p_mission_key);
    IF NOT v_verified THEN
      RETURN jsonb_build_object('ok', false, 'not_verified', true, 'error', 'Complete the real activity first — your action is verified automatically.');
    END IF;
    v_xp := CASE p_mission_key
      WHEN 'study_or_bookmark' THEN 15
      WHEN 'quiz_or_arcade' THEN 25
      WHEN 'review_or_request' THEN 20
    END;
  END IF;

  INSERT INTO public.daily_mission_claims (user_id, mission_date, mission_key, xp_awarded)
  VALUES (v_user, v_today, p_mission_key, v_xp)
  ON CONFLICT (user_id, mission_date, mission_key) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  IF v_inserted = 0 THEN
    RETURN jsonb_build_object('ok', false, 'already_claimed', true, 'error', 'Already claimed today.');
  END IF;

  UPDATE public.profiles
  SET points = COALESCE(points, 0) + v_xp
  WHERE id = v_user;

  RETURN jsonb_build_object('ok', true, 'mission_key', p_mission_key, 'xp_awarded', v_xp);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_daily_mission(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_daily_mission(text) TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Inter-House Reading & XP Wars (Classes 6–10 only)
--    A = Layam (White), B = Ragam (Red), C = Thalam (Blue), D = Bhavam (Green), E = Swaram (Yellow)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.house_wars_standings()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_caller_class text;
  v_caller_house text := NULL;
  v_caller_eligible boolean := false;
  v_standings jsonb;
  v_leader_xp bigint := 0;
BEGIN
  IF v_user IS NOT NULL THEN
    SELECT student_class INTO v_caller_class FROM public.profiles WHERE id = v_user;
    IF v_caller_class ~* '^\s*(class\s*)?0*(6|7|8|9|10)\s*[-/]?\s*([A-E])\s*$' THEN
      v_caller_eligible := true;
      v_caller_house := CASE upper(substring(v_caller_class FROM '([A-Ea-e])\s*$'))
        WHEN 'A' THEN 'Layam'
        WHEN 'B' THEN 'Ragam'
        WHEN 'C' THEN 'Thalam'
        WHEN 'D' THEN 'Bhavam'
        WHEN 'E' THEN 'Swaram'
      END;
    END IF;
  END IF;

  WITH houses(section_code, house_name, color_key, color_label) AS (
    VALUES
      ('A', 'Layam',  'white',  'White'),
      ('B', 'Ragam',  'red',    'Red'),
      ('C', 'Thalam', 'blue',   'Blue'),
      ('D', 'Bhavam', 'green',  'Green'),
      ('E', 'Swaram', 'yellow', 'Yellow')
  ),
  eligible_students AS (
    SELECT
      upper(substring(p.student_class FROM '([A-Ea-e])\s*$')) AS section_code,
      GREATEST(0, COALESCE(p.points, 0))::bigint AS xp
    FROM public.profiles p
    WHERE p.role = 'student'
      AND COALESCE(p.is_approved, true) = true
      AND p.student_class ~* '^\s*(class\s*)?0*(6|7|8|9|10)\s*[-/]?\s*([A-E])\s*$'
  ),
  aggregated AS (
    SELECT
      h.section_code,
      h.house_name,
      h.color_key,
      h.color_label,
      COUNT(e.xp)::int AS student_count,
      COALESCE(SUM(e.xp), 0)::bigint AS total_xp,
      CASE WHEN COUNT(e.xp) > 0 THEN ROUND(AVG(e.xp))::int ELSE 0 END AS avg_xp
    FROM houses h
    LEFT JOIN eligible_students e ON e.section_code = h.section_code
    GROUP BY h.section_code, h.house_name, h.color_key, h.color_label
  ),
  ranked AS (
    SELECT
      *,
      MAX(total_xp) OVER () AS leader_xp,
      ROW_NUMBER() OVER (ORDER BY total_xp DESC, avg_xp DESC, house_name ASC) AS rank
    FROM aggregated
  )
  SELECT
    COALESCE(jsonb_agg(
      jsonb_build_object(
        'rank', rank,
        'section', section_code,
        'house', house_name,
        'color', color_key,
        'color_label', color_label,
        'student_count', student_count,
        'total_xp', total_xp,
        'avg_xp', avg_xp,
        'gap_to_leader', (leader_xp - total_xp)
      ) ORDER BY rank
    ), '[]'::jsonb),
    COALESCE(MAX(leader_xp), 0)
  INTO v_standings, v_leader_xp
  FROM ranked;

  RETURN jsonb_build_object(
    'scope', 'Classes 6–10',
    'caller_eligible', v_caller_eligible,
    'caller_house', v_caller_house,
    'leader_xp', v_leader_xp,
    'standings', v_standings
  );
END;
$$;

REVOKE ALL ON FUNCTION public.house_wars_standings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.house_wars_standings() TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Daily "Guess the Book" Mini-Widget
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.guess_the_book_puzzles (
  id serial PRIMARY KEY,
  emoji_clue text NOT NULL,
  hint_text text NOT NULL,
  options jsonb NOT NULL,
  correct_option integer NOT NULL CHECK (correct_option >= 0 AND correct_option <= 3),
  book_title text NOT NULL,
  book_author text NOT NULL,
  search_query text NOT NULL
);

ALTER TABLE public.guess_the_book_puzzles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.guess_the_book_puzzles FROM anon, authenticated;

CREATE TABLE IF NOT EXISTS public.guess_the_book_attempts (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  puzzle_date date NOT NULL,
  puzzle_id integer NOT NULL REFERENCES public.guess_the_book_puzzles(id) ON DELETE CASCADE,
  selected_option integer NOT NULL,
  is_correct boolean NOT NULL,
  xp_awarded integer NOT NULL DEFAULT 0,
  answered_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, puzzle_date)
);

ALTER TABLE public.guess_the_book_attempts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS guess_the_book_attempts_read_own ON public.guess_the_book_attempts;
CREATE POLICY guess_the_book_attempts_read_own
  ON public.guess_the_book_attempts FOR SELECT TO authenticated
  USING (user_id = auth.uid());

REVOKE ALL ON TABLE public.guess_the_book_attempts FROM anon, authenticated;
GRANT SELECT ON public.guess_the_book_attempts TO authenticated;

-- Seed 15 kid-friendly KV library book puzzles (idempotent)
INSERT INTO public.guess_the_book_puzzles (id, emoji_clue, hint_text, options, correct_option, book_title, book_author, search_query)
VALUES
  (1,  '⚡🦉🏰', 'An orphan boy discovers on his 11th birthday that he is a wizard.', '["Percy Jackson", "Harry Potter", "The Hobbit", "Eragon"]'::jsonb, 1, 'Harry Potter and the Philosopher''s Stone', 'J. K. Rowling', 'Harry Potter'),
  (2,  '🚀🔥🇮🇳', 'Autobiography of India''s Missile Man inspiring young dreamers.', '["Target 3 Billion", "Ignited Minds", "Wings of Fire", "My Experiments with Truth"]'::jsonb, 2, 'Wings of Fire', 'A. P. J. Abdul Kalam', 'Wings of Fire'),
  (3,  '📓😅🏫', 'A hilarious middle-school journal full of cartoons and bad luck.', '["Diary of a Wimpy Kid", "Horrid Henry", "Tom Gates", "Big Nate"]'::jsonb, 0, 'Diary of a Wimpy Kid', 'Jeff Kinney', 'Diary of a Wimpy Kid'),
  (4,  '🐭🧀📰', 'A nervous journalist mouse who solves mysteries and loves cheese.', '["Stuart Little", "Geronimo Stilton", "Ratatouille", "Mouse Guard"]'::jsonb, 1, 'Geronimo Stilton Series', 'Geronimo Stilton', 'Geronimo Stilton'),
  (5,  '👦🐯🛶', 'A boy stranded on a lifeboat in the Pacific with a Bengal tiger.', '["Life of Pi", "The Jungle Book", "Robinson Crusoe", "Moby Dick"]'::jsonb, 0, 'Life of Pi', 'Yann Martel', 'Life of Pi'),
  (6,  '👧📚✨', 'A brilliant young girl who loves reading and discovers telekinetic powers.', '["Anne of Green Gables", "Matilda", "Alice in Wonderland", "Heidi"]'::jsonb, 1, 'Matilda', 'Roald Dahl', 'Matilda'),
  (7,  '🍫🎫🏭', 'Five golden tickets unlock a magical candy maker''s secret factory.', '["Willy Wonka''s Diary", "Charlie and the Chocolate Factory", "The BFG", "Sweet Tooth"]'::jsonb, 1, 'Charlie and the Chocolate Factory', 'Roald Dahl', 'Charlie and the Chocolate Factory'),
  (8,  '🐺👦🌴', 'Mowgli grows up in the Indian jungle raised by wolves.', '["Tarzan", "The Jungle Book", "Panchatantra", "Call of the Wild"]'::jsonb, 1, 'The Jungle Book', 'Rudyard Kipling', 'Jungle Book'),
  (9,  '🕵️‍♂️🔍🎻', 'The world''s most famous detective living at 221B Baker Street.', '["Hercule Poirot", "Hardy Boys", "Sherlock Holmes", "Nancy Drew"]'::jsonb, 2, 'The Adventures of Sherlock Holmes', 'Arthur Conan Doyle', 'Sherlock Holmes'),
  (10, '🐮🌾🇮🇳', 'Premchand''s classic Hindi novel about a poor farmer named Hori.', '["Godaan", "Gaban", "Nirmala", "Karmabhoomi"]'::jsonb, 0, 'Godaan', 'Munshi Premchand', 'Godaan'),
  (11, '🦁🧙‍♀️🚪', 'Four siblings step through a wooden wardrobe into a snowy magical land.', '["The Hobbit", "The Chronicles of Narnia", "Inkheart", "Bridge to Terabithia"]'::jsonb, 1, 'The Lion, the Witch and the Wardrobe', 'C. S. Lewis', 'Narnia'),
  (12, '🔱⚡🏛️', 'A modern boy learns he is the son of Poseidon, the Greek sea god.', '["Percy Jackson", "Magnus Chase", "The Alchemist", "Iliad"]'::jsonb, 0, 'Percy Jackson & the Lightning Thief', 'Rick Riordan', 'Percy Jackson'),
  (13, '🐑🏜️💰', 'A shepherd boy travels to Egypt in search of his Personal Legend.', '["Siddhartha", "The Alchemist", "The Little Prince", "Kite Runner"]'::jsonb, 1, 'The Alchemist', 'Paulo Coelho', 'The Alchemist'),
  (14, '👨‍👩‍👧‍👦🚂🌄', 'A collection of warm stories set in the hills of Mussoorie and Dehradun.', '["The Room on the Roof", "Malgudi Days", "Swami and Friends", "Train to Pakistan"]'::jsonb, 0, 'The Room on the Roof', 'Ruskin Bond', 'Ruskin Bond'),
  (15, '👦🏏🏘️', 'Adventures of Swami in the fictional South Indian town of Malgudi.', '["The Guide", "Swami and Friends", "Vendor of Sweets", "Godaan"]'::jsonb, 1, 'Swami and Friends', 'R. K. Narayan', 'Swami and Friends')
ON CONFLICT (id) DO NOTHING;

CREATE OR REPLACE FUNCTION public.guess_the_book_today()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_count integer;
  v_offset integer;
  v_puzzle public.guess_the_book_puzzles%ROWTYPE;
  v_attempt public.guess_the_book_attempts%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT count(*) INTO v_count FROM public.guess_the_book_puzzles;
  IF v_count = 0 THEN
    RETURN jsonb_build_object('available', false);
  END IF;

  v_offset := ((v_today - DATE '2026-01-01') % v_count + v_count) % v_count;
  SELECT * INTO v_puzzle FROM public.guess_the_book_puzzles ORDER BY id OFFSET v_offset LIMIT 1;

  SELECT * INTO v_attempt
  FROM public.guess_the_book_attempts
  WHERE user_id = v_user AND puzzle_date = v_today;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'available', true,
      'answered', true,
      'puzzle_id', v_puzzle.id,
      'emoji_clue', v_puzzle.emoji_clue,
      'hint_text', v_puzzle.hint_text,
      'options', v_puzzle.options,
      'selected_option', v_attempt.selected_option,
      'correct_option', v_puzzle.correct_option,
      'is_correct', v_attempt.is_correct,
      'xp_awarded', v_attempt.xp_awarded,
      'book_title', v_puzzle.book_title,
      'book_author', v_puzzle.book_author,
      'search_query', v_puzzle.search_query
    );
  END IF;

  RETURN jsonb_build_object(
    'available', true,
    'answered', false,
    'puzzle_id', v_puzzle.id,
    'emoji_clue', v_puzzle.emoji_clue,
    'hint_text', v_puzzle.hint_text,
    'options', v_puzzle.options
  );
END;
$$;

REVOKE ALL ON FUNCTION public.guess_the_book_today() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.guess_the_book_today() TO authenticated;

CREATE OR REPLACE FUNCTION public.submit_guess_the_book(p_selected_option integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_count integer;
  v_offset integer;
  v_puzzle public.guess_the_book_puzzles%ROWTYPE;
  v_is_correct boolean;
  v_xp integer := 0;
  v_inserted integer := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_selected_option IS NULL OR p_selected_option < 0 OR p_selected_option > 3 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Choose one of the 4 options.');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(v_user::text || ':guess:' || v_today::text, 77));

  IF EXISTS (SELECT 1 FROM public.guess_the_book_attempts WHERE user_id = v_user AND puzzle_date = v_today) THEN
    RETURN jsonb_build_object('ok', false, 'already_answered', true, 'error', 'You already answered today''s Guess the Book!');
  END IF;

  SELECT count(*) INTO v_count FROM public.guess_the_book_puzzles;
  v_offset := ((v_today - DATE '2026-01-01') % v_count + v_count) % v_count;
  SELECT * INTO v_puzzle FROM public.guess_the_book_puzzles ORDER BY id OFFSET v_offset LIMIT 1;

  v_is_correct := (p_selected_option = v_puzzle.correct_option);
  v_xp := CASE WHEN v_is_correct THEN 10 ELSE 0 END;

  INSERT INTO public.guess_the_book_attempts (user_id, puzzle_date, puzzle_id, selected_option, is_correct, xp_awarded)
  VALUES (v_user, v_today, v_puzzle.id, p_selected_option, v_is_correct, v_xp)
  ON CONFLICT (user_id, puzzle_date) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  IF v_inserted = 0 THEN
    RETURN jsonb_build_object('ok', false, 'already_answered', true, 'error', 'You already answered today''s Guess the Book!');
  END IF;

  IF v_xp > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points, 0) + v_xp WHERE id = v_user;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'is_correct', v_is_correct,
    'selected_option', p_selected_option,
    'correct_option', v_puzzle.correct_option,
    'xp_awarded', v_xp,
    'book_title', v_puzzle.book_title,
    'book_author', v_puzzle.book_author,
    'search_query', v_puzzle.search_query
  );
END;
$$;

REVOKE ALL ON FUNCTION public.submit_guess_the_book(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_guess_the_book(integer) TO authenticated;
