CREATE OR REPLACE FUNCTION public.award_first_quiz_attempt_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_multiplier numeric := 1;
  v_title text;
  v_base integer;
BEGIN
  IF COALESCE(NEW.answers ->> 'league', 'false') <> 'true' AND NEW.points_earned > 0 THEN
    SELECT COALESCE(MAX(b.multiplier), 1)
      INTO v_multiplier
    FROM public.user_xp_boosts b
    WHERE b.user_id = NEW.user_id
      AND b.starts_at <= now()
      AND b.expires_at > now();

    SELECT q.title INTO v_title FROM public.quizzes q WHERE q.id = NEW.quiz_id;
    v_base := NEW.points_earned;
    PERFORM set_config(
      'app.points_reason',
      CASE WHEN v_multiplier > 1 THEN
        format('Quiz: %s · %s base XP + %s 2× boost XP', COALESCE(v_title, 'Quiz'), v_base, ROUND(v_base * (v_multiplier - 1))::integer)
      ELSE
        format('Quiz: %s · %s XP', COALESCE(v_title, 'Quiz'), v_base)
      END,
      true
    );
    UPDATE public.profiles
    SET points = COALESCE(points, 0) + NEW.points_earned
    WHERE id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$;
