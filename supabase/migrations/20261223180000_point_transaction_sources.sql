-- Record human-readable credit & debit sources in public.point_transactions
-- using transaction-local GUC `app.points_reason` set by RPCs right before updating profiles.points.

CREATE OR REPLACE FUNCTION public.log_profile_points_balance_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta integer;
  v_reason text;
  v_actor uuid := auth.uid();
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_delta := COALESCE(NEW.points, 0);
  ELSE
    v_delta := COALESCE(NEW.points, 0) - COALESCE(OLD.points, 0);
  END IF;

  IF v_delta = 0 THEN
    RETURN NEW;
  END IF;

  v_reason := NULLIF(btrim(COALESCE(current_setting('app.points_reason', true), '')), '');

  IF v_reason IS NULL THEN
    IF v_actor IS NOT NULL AND v_actor <> NEW.id AND public.is_staff_or_admin(v_actor) THEN
      v_reason := CASE WHEN v_delta > 0 THEN 'Staff points credit' ELSE 'Staff points deduction' END;
    ELSE
      v_reason := CASE WHEN v_delta > 0 THEN 'Points added to account' ELSE 'Points removed from account' END;
    END IF;
  END IF;

  INSERT INTO public.point_transactions (
    user_id,
    actor_id,
    delta,
    balance_after,
    event_type,
    description
  ) VALUES (
    NEW.id,
    v_actor,
    v_delta,
    COALESCE(NEW.points, 0),
    CASE WHEN v_delta > 0 THEN 'credit' ELSE 'debit' END,
    v_reason
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.log_profile_points_balance_change() FROM PUBLIC, anon, authenticated;

-- 1. Daily Missions + Mystery Chest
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
  v_label text;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  IF p_mission_key NOT IN ('study_or_bookmark', 'quiz_or_arcade', 'review_or_request', 'daily_chest') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Invalid mission key.');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(v_user::text || ':' || v_today::text, 41));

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
    v_label := 'Daily Mission: Mystery Bonus Chest';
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
    v_label := CASE p_mission_key
      WHEN 'study_or_bookmark' THEN 'Daily Mission: Study or Bookmark'
      WHEN 'quiz_or_arcade' THEN 'Daily Mission: Quiz or Arcade Game'
      WHEN 'review_or_request' THEN 'Daily Mission: Review, Guess, or Borrow'
    END;
  END IF;

  INSERT INTO public.daily_mission_claims (user_id, mission_date, mission_key, xp_awarded)
  VALUES (v_user, v_today, p_mission_key, v_xp)
  ON CONFLICT (user_id, mission_date, mission_key) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  IF v_inserted = 0 THEN
    RETURN jsonb_build_object('ok', false, 'already_claimed', true, 'error', 'Already claimed today.');
  END IF;

  PERFORM set_config('app.points_reason', v_label, true);
  UPDATE public.profiles SET points = COALESCE(points, 0) + v_xp WHERE id = v_user;

  RETURN jsonb_build_object('ok', true, 'mission_key', p_mission_key, 'xp_awarded', v_xp);
END;
$$;

-- 2. Guess the Book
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
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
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
    PERFORM set_config('app.points_reason', 'Guess the Book: ' || v_puzzle.book_title, true);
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

-- 3. Book Review Reactions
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
  IF v_author IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'Review not found.'); END IF;
  IF v_author = v_user THEN RETURN jsonb_build_object('ok', false, 'error', 'You cannot react to your own review.'); END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_review_id::text || ':' || v_user::text, 101));

  SELECT EXISTS (
    SELECT 1 FROM public.book_review_reactions
    WHERE review_id = p_review_id AND user_id = v_user AND emoji = p_emoji
  ) INTO v_exists;

  IF v_exists THEN
    DELETE FROM public.book_review_reactions
    WHERE review_id = p_review_id AND user_id = v_user AND emoji = p_emoji;
    RETURN jsonb_build_object('ok', true, 'action', 'removed', 'emoji', p_emoji);
  END IF;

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

    IF COALESCE(v_current_daily_xp, 0) < 15 THEN
      v_bonus := LEAST(3, 15 - COALESCE(v_current_daily_xp, 0));
      INSERT INTO public.review_reaction_xp_ledger (author_id, xp_date, xp_awarded)
      VALUES (v_author, v_today, v_bonus)
      ON CONFLICT (author_id, xp_date)
      DO UPDATE SET xp_awarded = public.review_reaction_xp_ledger.xp_awarded + v_bonus;

      PERFORM set_config('app.points_reason', 'Review Reaction: Classmate appreciated your review', true);
      UPDATE public.profiles SET points = COALESCE(points, 0) + v_bonus WHERE id = v_author;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok', true, 'action', 'added', 'emoji', p_emoji, 'author_xp_awarded', v_bonus);
END;
$$;

-- 4. Monthly Reading Passport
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
  v_label text;
  v_inserted integer := 0;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  v_status := public.reading_passport_status();
  v_season := v_status->>'season_key';
  v_label := v_status->>'season_label';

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

  PERFORM set_config('app.points_reason', 'Reading Passport: ' || COALESCE(v_label, v_season) || ' Bonus', true);
  UPDATE public.profiles SET points = COALESCE(points, 0) + 50 WHERE id = v_user;
  RETURN jsonb_build_object('ok', true, 'xp_awarded', 50, 'season_key', v_season);
END;
$$;

-- 5. XP Shop Purchases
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

-- 6. Reading Duels Payout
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
          PERFORM set_config('app.points_reason', 'Reading Duel: 7-day winner bonus', true);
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
