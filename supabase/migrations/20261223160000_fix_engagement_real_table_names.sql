-- Fix engagement verification RPCs to use the exact production table & column names:
--   book_wishlist (created_at)      [was: wishlist]
--   book_requests (created_at)      [was: issue_requests]
--   book_issues (issue_date)        [was: issued_books.issued_date]
--   quiz_results (completed_at)     [was: quiz_results.created_at]
--   game_plays (played_at)          [was: game_scores]
--   study_resource_bookmarks (created_at)
--   study_chapter_progress (updated_at)
--   book_reviews (created_at)
--   guess_the_book_attempts (puzzle_date)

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
      SELECT EXISTS (
        SELECT 1 FROM public.study_resource_bookmarks
        WHERE user_id = p_user AND created_at >= v_start AND created_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.study_chapter_progress
        WHERE user_id = p_user AND updated_at >= v_start AND updated_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.book_wishlist') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.book_wishlist
        WHERE user_id = p_user AND created_at >= v_start AND created_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    RETURN false;

  ELSIF p_mission_key = 'quiz_or_arcade' THEN
    IF to_regclass('public.quiz_results') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.quiz_results
        WHERE user_id = p_user AND completed_at >= v_start AND completed_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.game_plays') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.game_plays
        WHERE user_id = p_user AND played_at >= v_start AND played_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    RETURN false;

  ELSIF p_mission_key = 'review_or_request' THEN
    IF to_regclass('public.book_reviews') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.book_reviews
        WHERE user_id = p_user AND created_at >= v_start AND created_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.book_requests') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.book_requests
        WHERE user_id = p_user AND created_at >= v_start AND created_at < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.book_issues') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.book_issues
        WHERE user_id = p_user AND issue_date >= v_start AND issue_date < v_end
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    IF to_regclass('public.guess_the_book_attempts') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.guess_the_book_attempts
        WHERE user_id = p_user AND puzzle_date = p_date
      ) INTO v_found;
      IF v_found THEN RETURN true; END IF;
    END IF;

    RETURN false;
  END IF;

  RETURN false;
END;
$$;

REVOKE ALL ON FUNCTION public._verify_daily_mission_evidence(uuid, date, text) FROM PUBLIC, anon, authenticated;

-- Fix Reading Passport monthly verification with real tables & columns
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
    SELECT count(*)::int INTO v_study_count
    FROM public.study_chapter_progress
    WHERE user_id = v_user AND updated_at >= v_month_start AND updated_at < v_month_end;
  END IF;

  IF to_regclass('public.quiz_results') IS NOT NULL THEN
    SELECT count(*)::int INTO v_quiz_count
    FROM public.quiz_results
    WHERE user_id = v_user AND completed_at >= v_month_start AND completed_at < v_month_end;
  END IF;

  IF to_regclass('public.book_issues') IS NOT NULL THEN
    SELECT count(*)::int INTO v_book_count
    FROM public.book_issues
    WHERE user_id = v_user AND issue_date >= v_month_start AND issue_date < v_month_end;
  END IF;

  IF to_regclass('public.book_reviews') IS NOT NULL THEN
    SELECT count(*)::int INTO v_review_count
    FROM public.book_reviews
    WHERE user_id = v_user AND created_at >= v_month_start AND created_at < v_month_end;
  END IF;

  IF to_regclass('public.guess_the_book_attempts') IS NOT NULL THEN
    SELECT count(*)::int INTO v_guess_count
    FROM public.guess_the_book_attempts
    WHERE user_id = v_user
      AND puzzle_date >= date_trunc('month', v_now_ist)::date
      AND puzzle_date < (date_trunc('month', v_now_ist) + interval '1 month')::date;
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
    jsonb_build_object('key', 'scholar',   'label', 'Scholar',     'desc', 'Study 2 chapters',      'current', v_study_count,  'target', 2, 'earned', v_study_count >= 2),
    jsonb_build_object('key', 'quizzer',   'label', 'Quiz Ace',    'desc', 'Finish 3 quizzes',      'current', v_quiz_count,   'target', 3, 'earned', v_quiz_count >= 3),
    jsonb_build_object('key', 'reader',    'label', 'Bookworm',    'desc', 'Borrow 1 book',         'current', v_book_count,   'target', 1, 'earned', v_book_count >= 1),
    jsonb_build_object('key', 'critic',    'label', 'Book Critic', 'desc', 'Write 1 book review',   'current', v_review_count, 'target', 1, 'earned', v_review_count >= 1),
    jsonb_build_object('key', 'detective', 'label', 'Clue Master', 'desc', 'Play Guess the Book 3x','current', v_guess_count,  'target', 3, 'earned', v_guess_count >= 3)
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

-- Fix Reading Duels score calculation with real tables & columns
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
    SELECT count(*)::int INTO v_quizzes
    FROM public.quiz_results
    WHERE user_id = p_user AND completed_at >= p_start AND completed_at <= p_end;
  END IF;

  IF to_regclass('public.study_chapter_progress') IS NOT NULL THEN
    SELECT count(*)::int INTO v_chapters
    FROM public.study_chapter_progress
    WHERE user_id = p_user AND updated_at >= p_start AND updated_at <= p_end;
  END IF;

  IF to_regclass('public.book_issues') IS NOT NULL THEN
    SELECT count(*)::int INTO v_books
    FROM public.book_issues
    WHERE user_id = p_user AND issue_date >= p_start AND issue_date <= p_end;
  END IF;

  RETURN COALESCE(v_quizzes, 0) + COALESCE(v_chapters, 0) + (COALESCE(v_books, 0) * 2);
END;
$$;

REVOKE ALL ON FUNCTION public._duel_score(uuid, timestamptz, timestamptz) FROM PUBLIC, anon, authenticated;
