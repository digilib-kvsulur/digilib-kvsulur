-- Restore remaining missing triggers, missing trigger functions, and clean
-- unique indexes lost during the 2026-12-26 schema incident, and backfill the
-- 161 uncredited book reviews posted after 2026-12-26 08:35:52.714885+00
-- (including any 2x XP boost active at review creation time).
--
-- Deliberately skipped:
--   - public.book_reviews.trg_validate_book_review (Dec 25 live reviews were
--     20-35 chars, so the 400-char trigger was not active prior to Dec 26)
--   - ncert_books_unique_chapter / v2 (2 existing duplicate curriculum rows)

-- ============================================================================
-- 1. Restore 3 missing trigger functions from existing migrations
-- ============================================================================
CREATE OR REPLACE FUNCTION public.update_challenge_progress_on_quiz()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public.update_challenge_progress(NEW.user_id, 'quiz_completed', 1);
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.set_student_library_barcode()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.role = 'student'
     AND NEW.admission_number IS NOT NULL
     AND trim(NEW.admission_number) <> ''
     AND (NEW.library_card_barcode IS NULL OR trim(NEW.library_card_barcode) = '') THEN
    NEW.library_card_barcode := 'KVS-' || upper(trim(NEW.admission_number));
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.enforce_community_post_hourly_rate_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_recent_posts integer;
BEGIN
  IF NEW.scheduled_for IS NOT NULL THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE' AND OLD.scheduled_for IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT p.role INTO v_role FROM public.profiles AS p WHERE p.id = NEW.user_id;
  IF v_role IN ('admin', 'librarian', 'teacher') THEN
    RETURN NEW;
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext(NEW.user_id::text));

  SELECT count(*)::integer INTO v_recent_posts
  FROM public.posts AS p
  WHERE p.user_id = NEW.user_id
    AND p.scheduled_for IS NULL
    AND p.created_at > now() - interval '1 hour'
    AND (TG_OP <> 'UPDATE' OR p.id <> NEW.id);

  IF v_recent_posts >= 8 THEN
    RAISE EXCEPTION 'COMMUNITY_POST_RATE_LIMIT: You have reached the hourly community posting pace limit.'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

-- ============================================================================
-- 2. Restore missing clean unique indexes (verified 0 duplicates live)
-- ============================================================================
CREATE UNIQUE INDEX IF NOT EXISTS game_plays_user_nonce_uidx ON public.game_plays (user_id, client_nonce) WHERE client_nonce IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_google_email ON public.profiles (LOWER(google_email)) WHERE google_email IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_library_card_barcode ON public.profiles (lower(trim(library_card_barcode))) WHERE library_card_barcode IS NOT NULL AND trim(library_card_barcode) <> '';
CREATE UNIQUE INDEX IF NOT EXISTS push_subscriptions_subscription_key_key ON public.push_subscriptions (subscription_key);
CREATE UNIQUE INDEX IF NOT EXISTS reading_goals_school_month ON public.reading_goals (month) WHERE user_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS reading_goals_user_month ON public.reading_goals (user_id, month) WHERE user_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS study_mock_attempts_one_active_idx ON public.study_mock_attempts (user_id, paper_id) WHERE status = 'active';
CREATE UNIQUE INDEX IF NOT EXISTS support_tickets_number_uq ON public.support_tickets (ticket_number);
create unique index if not exists vacation_one_active_campaign on public.vacation_campaigns ((true)) where status = 'active';
create unique index if not exists vacation_one_award_per_submission on public.vacation_point_events (submission_id) where kind = 'activity';
create unique index if not exists vacation_one_bonus_per_milestone on public.vacation_point_events (campaign_id, student_id, milestone_days) where kind = 'streak_bonus';

-- ============================================================================
-- 3. Backfill 161 uncredited book reviews since 2026-12-26 08:35:52.714885+00
--    Temporarily drop live XP boost / badge / level-up triggers so historical
--    boosts are evaluated at br.created_at and re-create them right after.
-- ============================================================================
DROP TRIGGER IF EXISTS profiles_apply_active_xp_boost ON public.profiles;
DROP TRIGGER IF EXISTS trg_profile_points_badge ON public.profiles;
DROP TRIGGER IF EXISTS notify_level_up ON public.profiles;

DO $$
DECLARE
  v_pts integer := 50;
  v_row record;
  v_boost_xp integer;
  v_total_xp integer;
  v_reason text;
BEGIN
  BEGIN
    SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 50)
    INTO v_pts FROM public.system_settings WHERE key = 'points_per_review';
  EXCEPTION WHEN OTHERS THEN
    v_pts := 50;
  END;
  v_pts := COALESCE(v_pts, 50);

  IF v_pts > 0 THEN
    FOR v_row IN
      SELECT
        br.id,
        br.user_id,
        br.created_at,
        COALESCE((
          SELECT MAX(b.multiplier)
          FROM public.user_xp_boosts b
          WHERE b.user_id = br.user_id
            AND b.starts_at <= br.created_at
            AND b.expires_at > br.created_at
        ), 1) AS multiplier
      FROM public.book_reviews br
      WHERE br.created_at > '2026-12-26 08:35:52.714885+00'::timestamptz
        AND NOT EXISTS (
          SELECT 1
          FROM public.point_transactions pt
          WHERE pt.user_id = br.user_id
            AND pt.delta > 0
            AND pt.created_at BETWEEN br.created_at - interval '2 seconds'
                                  AND br.created_at + interval '2 seconds'
        )
      ORDER BY br.created_at, br.id
    LOOP
      v_boost_xp := CASE
        WHEN v_row.multiplier > 1 THEN ROUND(v_pts * (v_row.multiplier - 1))::integer
        ELSE 0
      END;
      v_total_xp := v_pts + v_boost_xp;

      v_reason := CASE
        WHEN v_boost_xp > 0 THEN
          format('Book review · %s base XP + %s 2× boost XP (backfilled)', v_pts, v_boost_xp)
        ELSE
          format('Book review · %s XP (backfilled)', v_pts)
      END;

      PERFORM set_config('app.points_reason', v_reason, true);

      UPDATE public.profiles
      SET points = COALESCE(points, 0) + v_total_xp
      WHERE id = v_row.user_id;

      IF v_boost_xp > 0 THEN
        INSERT INTO public.user_xp_boost_bonus_events (user_id, bonus_points, awarded_at)
        VALUES (v_row.user_id, v_boost_xp, v_row.created_at);
      END IF;
    END LOOP;
  END IF;
END $$;

SELECT set_config('app.points_reason', '', true);

CREATE TRIGGER profiles_apply_active_xp_boost
  BEFORE UPDATE OF points ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.apply_active_xp_boost();

CREATE TRIGGER trg_profile_points_badge
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_check_profile_badges();

CREATE TRIGGER notify_level_up
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_notify_level_up();

-- ============================================================================
-- 4. Restore all remaining missing triggers on public.* and auth.users
-- ============================================================================
DROP TRIGGER IF EXISTS notify_badge_award ON public.badge_awards;
CREATE TRIGGER notify_badge_award AFTER INSERT ON public.badge_awards FOR EACH ROW EXECUTE FUNCTION public.tg_notify_badge_award();
DROP TRIGGER IF EXISTS trg_add_badge_award_points ON public.badge_awards;
CREATE TRIGGER trg_add_badge_award_points AFTER INSERT ON public.badge_awards FOR EACH ROW EXECUTE FUNCTION public.add_badge_award_points();
DROP TRIGGER IF EXISTS trg_badges_updated_at ON public.badges;
CREATE TRIGGER trg_badges_updated_at BEFORE UPDATE ON public.badges FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_condemnation_financials ON public.book_condemnations;
CREATE TRIGGER trg_condemnation_financials BEFORE INSERT OR UPDATE ON public.book_condemnations FOR EACH ROW EXECUTE FUNCTION public.calculate_condemnation_financials();
DROP TRIGGER IF EXISTS enforce_issue_limits ON public.book_issues;
CREATE TRIGGER enforce_issue_limits BEFORE INSERT ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.tg_enforce_issue_limits();
DROP TRIGGER IF EXISTS notify_book_issue ON public.book_issues;
CREATE TRIGGER notify_book_issue AFTER INSERT ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.tg_notify_book_issue();
DROP TRIGGER IF EXISTS notify_book_return ON public.book_issues;
CREATE TRIGGER notify_book_return AFTER UPDATE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.tg_notify_book_return();
DROP TRIGGER IF EXISTS snapshot_issue_book ON public.book_issues;
CREATE TRIGGER snapshot_issue_book BEFORE INSERT OR UPDATE OF book_id ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.tg_snapshot_issue_book();
DROP TRIGGER IF EXISTS trg_award_issue_return_points ON public.book_issues;
CREATE TRIGGER trg_award_issue_return_points BEFORE INSERT OR UPDATE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.award_issue_return_points();
DROP TRIGGER IF EXISTS trg_create_fine_on_return ON public.book_issues;
CREATE TRIGGER trg_create_fine_on_return AFTER UPDATE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.create_fine_on_return();
DROP TRIGGER IF EXISTS trg_notify_on_book_return ON public.book_issues;
CREATE TRIGGER trg_notify_on_book_return AFTER UPDATE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.notify_on_book_return();
DROP TRIGGER IF EXISTS trg_notify_reservation_on_return ON public.book_issues;
CREATE TRIGGER trg_notify_reservation_on_return AFTER UPDATE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.notify_reservation_on_return();
DROP TRIGGER IF EXISTS trg_prevent_book_issues_hard_delete ON public.book_issues;
CREATE TRIGGER trg_prevent_book_issues_hard_delete BEFORE DELETE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.prevent_book_issues_hard_delete();
DROP TRIGGER IF EXISTS trg_update_book_issue_count ON public.book_issues;
CREATE TRIGGER trg_update_book_issue_count AFTER INSERT OR DELETE ON public.book_issues FOR EACH ROW EXECUTE FUNCTION public.update_book_issue_count();
DROP TRIGGER IF EXISTS trg_book_renewals_updated ON public.book_renewals;
CREATE TRIGGER trg_book_renewals_updated BEFORE UPDATE ON public.book_renewals FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_fulfill_reservation_on_request_approve ON public.book_requests;
CREATE TRIGGER trg_fulfill_reservation_on_request_approve AFTER UPDATE ON public.book_requests FOR EACH ROW EXECUTE FUNCTION public.fulfill_reservation_on_request_approve();
DROP TRIGGER IF EXISTS trg_book_reservations_updated ON public.book_reservations;
CREATE TRIGGER trg_book_reservations_updated BEFORE UPDATE ON public.book_reservations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_enforce_max_reservations ON public.book_reservations;
CREATE TRIGGER trg_enforce_max_reservations BEFORE INSERT OR UPDATE ON public.book_reservations FOR EACH ROW EXECUTE FUNCTION public.enforce_max_reservations();
DROP TRIGGER IF EXISTS trg_award_review_points ON public.book_reviews;
CREATE TRIGGER trg_award_review_points AFTER INSERT ON public.book_reviews FOR EACH ROW EXECUTE FUNCTION public.award_review_points();
DROP TRIGGER IF EXISTS trg_book_reviews_updated ON public.book_reviews;
CREATE TRIGGER trg_book_reviews_updated BEFORE UPDATE ON public.book_reviews FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_notify_wishlist_on_availability ON public.books;
CREATE TRIGGER trg_notify_wishlist_on_availability AFTER UPDATE ON public.books FOR EACH ROW EXECUTE FUNCTION public.notify_wishlist_on_availability();
DROP TRIGGER IF EXISTS career_resources_set_updated_at ON public.career_resources;
CREATE TRIGGER career_resources_set_updated_at BEFORE UPDATE ON public.career_resources FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS class_competitions_set_updated_at ON public.class_competitions;
CREATE TRIGGER class_competitions_set_updated_at BEFORE UPDATE ON public.class_competitions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_class_reading_lists_updated ON public.class_reading_lists;
CREATE TRIGGER trg_class_reading_lists_updated BEFORE UPDATE ON public.class_reading_lists FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS community_reports_set_updated_at ON public.community_reports;
CREATE TRIGGER community_reports_set_updated_at BEFORE UPDATE ON public.community_reports FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_enforce_event_registration_deadline ON public.event_registrations;
CREATE TRIGGER trg_enforce_event_registration_deadline BEFORE INSERT ON public.event_registrations FOR EACH ROW EXECUTE FUNCTION public.enforce_event_registration_deadline();
DROP TRIGGER IF EXISTS trg_enforce_event_submission_deadline ON public.event_submissions;
CREATE TRIGGER trg_enforce_event_submission_deadline BEFORE INSERT OR UPDATE ON public.event_submissions FOR EACH ROW EXECUTE FUNCTION public.enforce_event_submission_deadline();
DROP TRIGGER IF EXISTS trg_event_submissions_updated ON public.event_submissions;
CREATE TRIGGER trg_event_submissions_updated BEFORE UPDATE ON public.event_submissions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS notify_friendship ON public.friendships;
CREATE TRIGGER notify_friendship AFTER INSERT OR UPDATE ON public.friendships FOR EACH ROW EXECUTE FUNCTION public.tg_notify_friendship();
DROP TRIGGER IF EXISTS trg_friendships_updated_at ON public.friendships;
CREATE TRIGGER trg_friendships_updated_at BEFORE UPDATE ON public.friendships FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_game_content_updated ON public.game_content;
CREATE TRIGGER trg_game_content_updated BEFORE UPDATE ON public.game_content FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_games_updated ON public.games;
CREATE TRIGGER trg_games_updated BEFORE UPDATE ON public.games FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_library_events_updated ON public.library_events;
CREATE TRIGGER trg_library_events_updated BEFORE UPDATE ON public.library_events FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS trg_streak_badge ON public.login_streaks;
CREATE TRIGGER trg_streak_badge AFTER INSERT OR UPDATE ON public.login_streaks FOR EACH ROW EXECUTE FUNCTION public.tg_check_user_badges();
DROP TRIGGER IF EXISTS trg_monthly_goals_updated ON public.monthly_reading_goals;
CREATE TRIGGER trg_monthly_goals_updated BEFORE UPDATE ON public.monthly_reading_goals FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS notes_set_updated_at ON public.notes;
CREATE TRIGGER notes_set_updated_at BEFORE UPDATE ON public.notes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS notifications_dispatch_web_push ON public.notifications;
CREATE TRIGGER notifications_dispatch_web_push AFTER INSERT ON public.notifications REFERENCING NEW TABLE AS inserted_notifications FOR EACH STATEMENT EXECUTE FUNCTION public.dispatch_notification_web_push();
DROP TRIGGER IF EXISTS trg_notifications_guard_member_insert ON public.notifications;
CREATE TRIGGER trg_notifications_guard_member_insert BEFORE INSERT ON public.notifications FOR EACH ROW EXECUTE FUNCTION public.notifications_guard_member_insert();
DROP TRIGGER IF EXISTS notify_post_comment ON public.post_comments;
CREATE TRIGGER notify_post_comment AFTER INSERT ON public.post_comments FOR EACH ROW EXECUTE FUNCTION public.tg_notify_post_comment();
DROP TRIGGER IF EXISTS notify_post_like ON public.post_likes;
CREATE TRIGGER notify_post_like AFTER INSERT ON public.post_likes FOR EACH ROW EXECUTE FUNCTION public.tg_notify_post_like();
DROP TRIGGER IF EXISTS enforce_community_post_hourly_rate_limit ON public.posts;
CREATE TRIGGER enforce_community_post_hourly_rate_limit BEFORE INSERT OR UPDATE OF scheduled_for ON public.posts FOR EACH ROW EXECUTE FUNCTION public.enforce_community_post_hourly_rate_limit();
DROP TRIGGER IF EXISTS posts_set_updated_at ON public.posts;
CREATE TRIGGER posts_set_updated_at BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS set_notification_email_for_new_profile ON public.profiles;
CREATE TRIGGER set_notification_email_for_new_profile BEFORE INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_notification_email_for_new_profile();
DROP TRIGGER IF EXISTS trg_assign_invite_code ON public.profiles;
CREATE TRIGGER trg_assign_invite_code BEFORE INSERT ON profiles FOR EACH ROW EXECUTE FUNCTION assign_invite_code();
DROP TRIGGER IF EXISTS trg_set_student_library_barcode ON public.profiles;
CREATE TRIGGER trg_set_student_library_barcode BEFORE INSERT OR UPDATE OF admission_number, role, library_card_barcode ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_student_library_barcode();
DROP TRIGGER IF EXISTS trg_push_subscriptions_updated ON public.push_subscriptions;
CREATE TRIGGER trg_push_subscriptions_updated BEFORE UPDATE ON public.push_subscriptions FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();
DROP TRIGGER IF EXISTS trigger_quiz_challenge_progress ON public.quiz_results;
CREATE TRIGGER trigger_quiz_challenge_progress AFTER INSERT ON public.quiz_results FOR EACH ROW EXECUTE FUNCTION public.update_challenge_progress_on_quiz();
DROP TRIGGER IF EXISTS quiz_sessions_set_updated_at ON public.quiz_sessions;
CREATE TRIGGER quiz_sessions_set_updated_at BEFORE UPDATE ON public.quiz_sessions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS on_reading_history_insert ON public.reading_history;
CREATE TRIGGER on_reading_history_insert AFTER INSERT OR UPDATE OF status ON public.reading_history FOR EACH ROW EXECUTE FUNCTION public.award_approved_reading_points();
DROP TRIGGER IF EXISTS trg_enforce_reading_history_limits ON public.reading_history;
CREATE TRIGGER trg_enforce_reading_history_limits BEFORE INSERT ON public.reading_history FOR EACH ROW EXECUTE FUNCTION public.enforce_reading_history_limits();
DROP TRIGGER IF EXISTS trg_reading_badge ON public.reading_history;
CREATE TRIGGER trg_reading_badge AFTER INSERT OR UPDATE ON public.reading_history FOR EACH ROW EXECUTE FUNCTION public.tg_check_user_badges();
DROP TRIGGER IF EXISTS trigger_reading_challenge_progress ON public.reading_history;
CREATE TRIGGER trigger_reading_challenge_progress AFTER INSERT OR UPDATE ON public.reading_history FOR EACH ROW EXECUTE FUNCTION public.update_challenge_progress_on_reading();
DROP TRIGGER IF EXISTS skill_lessons_set_updated_at ON public.skill_lessons;
CREATE TRIGGER skill_lessons_set_updated_at BEFORE UPDATE ON public.skill_lessons FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS skill_tracks_set_updated_at ON public.skill_tracks;
CREATE TRIGGER skill_tracks_set_updated_at BEFORE UPDATE ON public.skill_tracks FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS study_material_review_audit ON public.study_materials;
CREATE TRIGGER study_material_review_audit BEFORE UPDATE ON public.study_materials FOR EACH ROW EXECUTE FUNCTION public.audit_study_material_review();
DROP TRIGGER IF EXISTS update_study_materials_updated_at ON public.study_materials;
CREATE TRIGGER update_study_materials_updated_at BEFORE UPDATE ON public.study_materials FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS notify_ticket_update ON public.support_tickets;
CREATE TRIGGER notify_ticket_update AFTER UPDATE ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.tg_notify_ticket_update();
DROP TRIGGER IF EXISTS set_ticket_number ON public.support_tickets;
CREATE TRIGGER set_ticket_number BEFORE INSERT ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.tg_set_ticket_number();
DROP TRIGGER IF EXISTS trg_assign_ticket_number ON public.support_tickets;
CREATE TRIGGER trg_assign_ticket_number BEFORE INSERT ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.assign_ticket_number_and_link();
DROP TRIGGER IF EXISTS trg_support_tickets_updated ON public.support_tickets;
CREATE TRIGGER trg_support_tickets_updated BEFORE UPDATE ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS user_feedback_set_updated_at ON public.user_feedback;
CREATE TRIGGER user_feedback_set_updated_at BEFORE UPDATE ON public.user_feedback FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
DROP TRIGGER IF EXISTS on_auth_user_email_updated ON auth.users;
CREATE TRIGGER on_auth_user_email_updated AFTER UPDATE OF email ON auth.users FOR EACH ROW EXECUTE FUNCTION public.sync_auth_user_email_to_profiles();
DROP TRIGGER IF EXISTS vacation_activity_guard_trg ON public.vacation_activities;
create trigger vacation_activity_guard_trg before insert or update on public.vacation_activities for each row execute function public.vacation_activity_guard();
