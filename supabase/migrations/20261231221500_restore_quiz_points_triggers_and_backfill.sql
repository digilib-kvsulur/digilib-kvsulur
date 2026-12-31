-- Restore missing quiz-points and XP-balance triggers lost during the
-- 2026-12-26 schema incident, and backfill the uncredited non-league quiz
-- attempts completed after 2026-12-26 08:35:52.714885+00 (including any 2x XP
-- boost that was active at the moment each quiz was completed).

-- 1. Restore single-attempt uniqueness for non-league quizzes.
CREATE UNIQUE INDEX IF NOT EXISTS quiz_results_one_non_league_attempt
  ON public.quiz_results (quiz_id, user_id)
  WHERE COALESCE(answers ->> 'league', 'false') <> 'true';

-- 2. Restore balance-sync and ledger triggers BEFORE the backfill so every
--    backfilled credit updates monthly_points and records a point_transactions
--    row. Deliberately defer profiles_apply_active_xp_boost until after the
--    backfill so historical boosts are evaluated at qr.completed_at rather than
--    now().
DROP TRIGGER IF EXISTS trigger_sync_monthly_points ON public.profiles;
CREATE TRIGGER trigger_sync_monthly_points
  BEFORE UPDATE OF points ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_monthly_points();

DROP TRIGGER IF EXISTS profiles_log_points_update ON public.profiles;
CREATE TRIGGER profiles_log_points_update
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (OLD.points IS DISTINCT FROM NEW.points)
  EXECUTE FUNCTION public.log_profile_points_balance_change();

-- 3. Backfill uncredited non-league first-attempt quiz results completed after
--    the last recorded point_transactions entry (2026-12-26 08:35:52.714885+00).
DO $$
DECLARE
  v_row record;
  v_boost_xp integer;
  v_total_xp integer;
  v_reason text;
BEGIN
  FOR v_row IN
    SELECT
      sub.id,
      sub.user_id,
      sub.quiz_id,
      sub.points_earned,
      sub.completed_at,
      sub.title,
      sub.multiplier
    FROM (
      SELECT
        qr.id,
        qr.user_id,
        qr.quiz_id,
        qr.points_earned,
        qr.completed_at,
        q.title,
        COALESCE((
          SELECT MAX(b.multiplier)
          FROM public.user_xp_boosts b
          WHERE b.user_id = qr.user_id
            AND b.starts_at <= qr.completed_at
            AND b.expires_at > qr.completed_at
        ), 1) AS multiplier,
        row_number() OVER (
          PARTITION BY qr.user_id, qr.quiz_id
          ORDER BY qr.completed_at, qr.id
        ) AS rn
      FROM public.quiz_results qr
      LEFT JOIN public.quizzes q ON q.id = qr.quiz_id
      WHERE COALESCE(qr.answers ->> 'league', 'false') <> 'true'
        AND qr.points_earned > 0
        AND qr.completed_at > '2026-12-26 08:35:52.714885+00'::timestamptz
        AND NOT EXISTS (
          SELECT 1
          FROM public.point_transactions pt
          WHERE pt.user_id = qr.user_id
            AND pt.delta > 0
            AND pt.created_at BETWEEN qr.completed_at - interval '2 seconds'
                                  AND qr.completed_at + interval '2 seconds'
        )
    ) sub
    WHERE sub.rn = 1
    ORDER BY sub.completed_at, sub.id
  LOOP
    v_boost_xp := CASE
      WHEN v_row.multiplier > 1 THEN ROUND(v_row.points_earned * (v_row.multiplier - 1))::integer
      ELSE 0
    END;
    v_total_xp := v_row.points_earned + v_boost_xp;

    v_reason := CASE
      WHEN v_boost_xp > 0 THEN
        format(
          'Quiz: %s · %s base XP + %s 2× boost XP (backfilled)',
          COALESCE(v_row.title, 'Quiz'),
          v_row.points_earned,
          v_boost_xp
        )
      ELSE
        format(
          'Quiz: %s · %s XP (backfilled)',
          COALESCE(v_row.title, 'Quiz'),
          v_row.points_earned
        )
    END;

    PERFORM set_config('app.points_reason', v_reason, true);

    UPDATE public.profiles
    SET points = COALESCE(points, 0) + v_total_xp
    WHERE id = v_row.user_id;

    IF v_boost_xp > 0 THEN
      INSERT INTO public.user_xp_boost_bonus_events (user_id, bonus_points, awarded_at)
      VALUES (v_row.user_id, v_boost_xp, v_row.completed_at);
    END IF;
  END LOOP;
END $$;

-- Clear transaction-local reason before restoring remaining triggers.
SELECT set_config('app.points_reason', '', true);

-- 4. Restore remaining XP boost, ledger insert, badge, level-up, and quiz
--    award triggers so all future quizzes credit immediately (with active 2x
--    boosts, point history, badges, and level-up notifications).
DROP TRIGGER IF EXISTS profiles_apply_active_xp_boost ON public.profiles;
CREATE TRIGGER profiles_apply_active_xp_boost
  BEFORE UPDATE OF points ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.apply_active_xp_boost();

DROP TRIGGER IF EXISTS profiles_log_points_insert ON public.profiles;
CREATE TRIGGER profiles_log_points_insert
  AFTER INSERT ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.log_profile_points_balance_change();

DROP TRIGGER IF EXISTS trg_profile_points_badge ON public.profiles;
CREATE TRIGGER trg_profile_points_badge
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_check_profile_badges();

DROP TRIGGER IF EXISTS notify_level_up ON public.profiles;
CREATE TRIGGER notify_level_up
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_notify_level_up();

DROP TRIGGER IF EXISTS quiz_results_award_first_attempt_points ON public.quiz_results;
CREATE TRIGGER quiz_results_award_first_attempt_points
  AFTER INSERT ON public.quiz_results
  FOR EACH ROW
  EXECUTE FUNCTION public.award_first_quiz_attempt_points();

DROP TRIGGER IF EXISTS trg_quiz_badge ON public.quiz_results;
CREATE TRIGGER trg_quiz_badge
  AFTER INSERT ON public.quiz_results
  FOR EACH ROW
  EXECUTE FUNCTION public.tg_check_user_badges();
