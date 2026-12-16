-- ============================================================================
-- Notification system hardening
--
-- Problems fixed here:
--   1. `notifications.is_read` is a single flag per row, so a broadcast
--      (target_user_id IS NULL) was marked read for EVERY user as soon as one
--      person opened it. Read state is now tracked per recipient.
--   2. Only admins could INSERT notifications, so every notification created
--      by students/staff clients (community tags, avatar XP, moderation,
--      vacation teams, lost book reports...) silently failed under RLS.
--   3. There was no server-side guard against notification spam.
--   4. Unread counts and the inbox feed had no per-user server-side source of
--      truth, so the bell badge drifted from reality.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Per-user read receipts
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notification_reads (
  notification_id uuid NOT NULL REFERENCES public.notifications(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  read_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT notification_reads_pkey PRIMARY KEY (notification_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_notification_reads_user
  ON public.notification_reads (user_id);

ALTER TABLE public.notification_reads ENABLE ROW LEVEL SECURITY;

-- Clients only read their own receipts (the feed/count RPCs do the joining).
-- Writes go through the SECURITY DEFINER RPCs below.
REVOKE ALL ON public.notification_reads FROM anon, authenticated;
GRANT SELECT ON public.notification_reads TO authenticated;
GRANT ALL ON public.notification_reads TO service_role;

DROP POLICY IF EXISTS "Users can view own read receipts" ON public.notification_reads;
CREATE POLICY "Users can view own read receipts"
ON public.notification_reads FOR SELECT
TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Admins can view read receipts" ON public.notification_reads;
CREATE POLICY "Admins can view read receipts"
ON public.notification_reads FOR SELECT
TO authenticated
USING (public.get_profile_role(auth.uid()) = 'admin');

-- ----------------------------------------------------------------------------
-- 2. Insert permissions
-- ----------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON public.notifications TO authenticated;
GRANT ALL ON public.notifications TO service_role;

DROP POLICY IF EXISTS "Admins can insert notifications" ON public.notifications;

-- Staff may broadcast (target_user_id IS NULL) and target anyone.
DROP POLICY IF EXISTS "Staff can insert notifications" ON public.notifications;
CREATE POLICY "Staff can insert notifications"
ON public.notifications FOR INSERT
TO authenticated
WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- Any authenticated member may send a targeted notification (including to
-- themselves), always recorded as sent by themselves. This restores community
-- tagging, moderation notices, vacation team invites and similar alerts that
-- were silently failing under the old admin-only INSERT policy.
DROP POLICY IF EXISTS "Members can send targeted notifications" ON public.notifications;
CREATE POLICY "Members can send targeted notifications"
ON public.notifications FOR INSERT
TO authenticated
WITH CHECK (sent_by = auth.uid() AND target_user_id IS NOT NULL);

-- Read state is now owned per user by notification_reads; the old blanket
-- UPDATE policy let anybody flip `is_read` on shared broadcast rows.
DROP POLICY IF EXISTS "Users can mark notifications as read" ON public.notifications;

-- ----------------------------------------------------------------------------
-- 3. Anti-spam guard for non-staff inserts
--    - normalises length and type
--    - drops exact duplicates sent within 30 seconds
--    - caps a member at 60 notifications per rolling hour
--    Skipped for service_role / database triggers (auth.uid() IS NULL).
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notifications_guard_member_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_recent integer;
BEGIN
  -- Audit every client-created row even when the caller omits sent_by
  -- (several admin screens insert notification batches without it).
  IF v_uid IS NOT NULL AND NEW.sent_by IS NULL THEN
    NEW.sent_by := v_uid;
  END IF;

  IF v_uid IS NULL OR public.is_staff_or_admin(v_uid) THEN
    RETURN NEW;
  END IF;

  -- Never let a member forge authorship or broadcast.
  NEW.sent_by := v_uid;
  IF NEW.target_user_id IS NULL THEN
    RETURN NULL;
  END IF;

  NEW.title := left(coalesce(NEW.title, ''), 160);
  NEW.message := left(coalesce(NEW.message, ''), 1000);
  NEW.is_read := false;
  IF NEW.type IS NULL OR NEW.type NOT IN ('info', 'success', 'warning', 'award', 'points') THEN
    NEW.type := 'info';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.notifications n
    WHERE n.target_user_id = NEW.target_user_id
      AND n.sent_by = v_uid
      AND n.title = NEW.title
      AND n.message = NEW.message
      AND n.created_at > now() - interval '30 seconds'
  ) THEN
    RETURN NULL;
  END IF;

  SELECT count(*) INTO v_recent
  FROM public.notifications n
  WHERE n.sent_by = v_uid
    AND n.target_user_id IS DISTINCT FROM v_uid
    AND n.created_at > now() - interval '1 hour';

  -- Silently skip instead of raising: this trigger also runs for rows created
  -- by SECURITY DEFINER flows, and aborting the transaction would break the
  -- action that produced the notification.
  IF v_recent >= 60 THEN
    RAISE WARNING 'Notification rate limit reached for user %, dropping extra notification', v_uid;
    RETURN NULL;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.notifications_guard_member_insert() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notifications_guard_member_insert ON public.notifications;
CREATE TRIGGER trg_notifications_guard_member_insert
BEFORE INSERT ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.notifications_guard_member_insert();

-- ----------------------------------------------------------------------------
-- 4. Read-state RPCs (single source of truth for the client)
-- ----------------------------------------------------------------------------

-- Inbox feed: targeted rows plus broadcasts, with per-user read state.
-- Pagination uses a composite (created_at, id) cursor because bulk sends give
-- every row the same timestamp; a created_at-only cursor would skip rows.
DROP FUNCTION IF EXISTS public.notification_feed(integer, timestamptz, boolean);

CREATE OR REPLACE FUNCTION public.notification_feed(
  p_limit integer DEFAULT 30,
  p_before timestamptz DEFAULT NULL,
  p_before_id uuid DEFAULT NULL,
  p_only_unread boolean DEFAULT false
)
RETURNS TABLE (
  id uuid,
  title text,
  message text,
  type text,
  is_read boolean,
  created_at timestamptz,
  image_url text,
  action_link text,
  target_user_id uuid
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    n.id,
    n.title,
    n.message,
    n.type,
    (
      r.user_id IS NOT NULL
      OR (n.target_user_id IS NOT NULL AND n.is_read)
    ) AS is_read,
    n.created_at,
    n.image_url,
    n.action_link,
    n.target_user_id
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = auth.uid()
  WHERE auth.uid() IS NOT NULL
    AND (n.target_user_id = auth.uid() OR n.target_user_id IS NULL)
    AND (
      p_before IS NULL
      OR (n.created_at, n.id) < (p_before, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid))
    )
    AND (
      NOT coalesce(p_only_unread, false)
      OR (r.user_id IS NULL AND NOT (n.target_user_id IS NOT NULL AND n.is_read))
    )
  ORDER BY n.created_at DESC, n.id DESC
  LIMIT greatest(1, least(coalesce(p_limit, 30), 100))
$$;

REVOKE ALL ON FUNCTION public.notification_feed(integer, timestamptz, uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_feed(integer, timestamptz, uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_unread_count()
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT count(*)::bigint
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = auth.uid()
  WHERE auth.uid() IS NOT NULL
    AND (n.target_user_id = auth.uid() OR n.target_user_id IS NULL)
    AND r.user_id IS NULL
    AND NOT (n.target_user_id IS NOT NULL AND n.is_read)
$$;

REVOKE ALL ON FUNCTION public.notification_unread_count() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_unread_count() TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_mark_read(p_ids uuid[])
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_ids IS NULL OR cardinality(p_ids) = 0 THEN
    RETURN 0;
  END IF;

  INSERT INTO public.notification_reads (notification_id, user_id)
  SELECT n.id, v_uid
  FROM public.notifications n
  WHERE n.id = ANY (p_ids)
    AND (n.target_user_id = v_uid OR n.target_user_id IS NULL)
  ON CONFLICT (notification_id, user_id) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;

  -- Keep the legacy row flag meaningful for targeted notifications so older
  -- screens and the admin history keep working.
  UPDATE public.notifications n
  SET is_read = true
  WHERE n.id = ANY (p_ids)
    AND n.target_user_id = v_uid
    AND n.is_read = false;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_mark_read(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_mark_read(uuid[]) TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_mark_all_read()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  INSERT INTO public.notification_reads (notification_id, user_id)
  SELECT n.id, v_uid
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = v_uid
  WHERE (n.target_user_id = v_uid OR n.target_user_id IS NULL)
    AND r.user_id IS NULL
    AND NOT (n.target_user_id IS NOT NULL AND n.is_read)
  ON CONFLICT (notification_id, user_id) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE public.notifications n
  SET is_read = true
  WHERE n.target_user_id = v_uid
    AND n.is_read = false;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_mark_all_read() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_mark_all_read() TO authenticated;

-- ----------------------------------------------------------------------------
-- 5. Support indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_notifications_feed
  ON public.notifications (created_at DESC, id DESC);

-- ----------------------------------------------------------------------------
-- 6. Helpers used by user facing flows
-- ----------------------------------------------------------------------------

-- Notify every librarian/admin/teacher without leaking a broadcast to students.
CREATE OR REPLACE FUNCTION public.notify_admins(
  p_title text,
  p_message text,
  p_type text DEFAULT 'warning'
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF coalesce(trim(p_title), '') = '' OR coalesce(trim(p_message), '') = '' THEN
    RAISE EXCEPTION 'Title and message are required';
  END IF;

  INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
  SELECT left(trim(p_title), 160),
         left(trim(p_message), 1000),
         CASE WHEN p_type IN ('info', 'success', 'warning', 'award', 'points') THEN p_type ELSE 'info' END,
         p.id,
         v_uid
  FROM public.profiles p
  WHERE lower(coalesce(p.role, '')) IN ('admin', 'teacher', 'staff', 'librarian', 'moderator');

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_admins(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notify_admins(text, text, text) TO authenticated;

-- Push delivery health probe for the admin notification panel. Push is sent by
-- a database trigger through pg_net, authenticated with Vault secrets; this
-- makes a silent misconfiguration visible instead of failing invisibly.
CREATE OR REPLACE FUNCTION public.notification_push_status()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, vault
AS $$
DECLARE
  v_url boolean := false;
  v_secret boolean := false;
  v_pg_net boolean := false;
  v_total bigint := 0;
  v_web bigint := 0;
BEGIN
  IF public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only admins can inspect push delivery';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets WHERE name = 'supabase_url'
  ) INTO v_url;

  SELECT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets WHERE name = 'push_webhook_secret'
  ) INTO v_secret;

  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE p.proname = 'http_post'
  ) INTO v_pg_net;

  SELECT count(*) INTO v_total FROM public.push_subscriptions;
  SELECT count(*) INTO v_web
  FROM public.push_subscriptions
  WHERE subscription_object->>'type' IS DISTINCT FROM 'capacitor';

  RETURN jsonb_build_object(
    'vault_url', v_url,
    'vault_secret', v_secret,
    'pg_net', v_pg_net,
    'total_subscriptions', v_total,
    'web_subscriptions', v_web
  );
EXCEPTION
  WHEN undefined_table OR invalid_schema_name OR undefined_object THEN
    RETURN jsonb_build_object(
      'vault_url', v_url,
      'vault_secret', v_secret,
      'pg_net', v_pg_net,
      'total_subscriptions', v_total,
      'web_subscriptions', v_web
    );
END;
$$;

REVOKE ALL ON FUNCTION public.notification_push_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_push_status() TO authenticated;

-- ----------------------------------------------------------------------------
-- 8. Housekeeping: keep the table from growing without bound.
--    Called by admins from the notification panel.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notification_purge_old(p_days integer DEFAULT 180)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_days integer := greatest(7, least(coalesce(p_days, 180), 3650));
  v_count integer := 0;
BEGIN
  IF public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only admins can purge notifications';
  END IF;

  DELETE FROM public.notifications
  WHERE created_at < now() - make_interval(days => v_days);

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_purge_old(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_purge_old(integer) TO authenticated;
