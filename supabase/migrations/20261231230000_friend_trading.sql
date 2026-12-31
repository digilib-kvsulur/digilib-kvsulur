-- ============================================================================
-- Friend Trading: peer-to-peer XP points & XP Shop cosmetic item trading
--
-- Features:
--   - Two-way swaps AND one-way gifts between accepted mutual student friends
--   - Ledger event types 'trade_in' and 'trade_out' excluded from
--     public.student_earned_xp() so friends cannot ping-pong XP for rank
--   - Item ownership transfers update public.user_xp_purchases.user_id in place
--     (preserving admin_xp_shop_analytics spend totals) and auto-unequip from
--     the previous owner
--   - Perks and XP boosts are non-tradable consumables
--   - Limits: max 1,000 XP/side, max 3 items/side, max 5 accepted trades/IST day,
--     72-hour offer expiry, pending item reservation (no XP escrow noise)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Extend point_transactions event types & protect leaderboard fairness
-- ----------------------------------------------------------------------------
ALTER TABLE public.point_transactions
  DROP CONSTRAINT IF EXISTS point_transactions_event_type_check;

ALTER TABLE public.point_transactions
  ADD CONSTRAINT point_transactions_event_type_check
  CHECK (event_type IN ('opening_balance', 'credit', 'debit', 'trade_in', 'trade_out'));

CREATE OR REPLACE FUNCTION public.log_profile_points_balance_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta integer;
  v_reason text;
  v_event_override text;
  v_event_type text;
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
  v_event_override := NULLIF(btrim(COALESCE(current_setting('app.points_event_type', true), '')), '');

  IF v_event_override = 'trade_in' AND v_delta > 0 THEN
    v_event_type := 'trade_in';
  ELSIF v_event_override = 'trade_out' AND v_delta < 0 THEN
    v_event_type := 'trade_out';
  ELSE
    v_event_type := CASE WHEN v_delta > 0 THEN 'credit' ELSE 'debit' END;
  END IF;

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
    v_event_type,
    v_reason
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.log_profile_points_balance_change() FROM PUBLIC, anon, authenticated;

-- Never count traded XP toward earned-XP leaderboard standings.
CREATE OR REPLACE FUNCTION public.student_earned_xp(p_user_id uuid, p_period text DEFAULT 'lifetime')
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(SUM(GREATEST(pt.delta, 0)), 0)::bigint
  FROM public.point_transactions pt
  WHERE pt.user_id = p_user_id
    AND pt.event_type <> 'trade_in'
    AND (p_period <> 'monthly' OR pt.created_at >= date_trunc('month', now()));
$$;
REVOKE ALL ON FUNCTION public.student_earned_xp(uuid, text) FROM PUBLIC, anon, authenticated;

-- Never double traded XP with an active 2x XP boost.
CREATE OR REPLACE FUNCTION public.apply_active_xp_boost()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_base_delta integer;
  v_multiplier numeric := 1;
  v_bonus integer;
BEGIN
  IF COALESCE(current_setting('app.points_event_type', true), '') IN ('trade_in', 'trade_out') THEN
    RETURN NEW;
  END IF;

  v_base_delta := COALESCE(NEW.points, 0) - COALESCE(OLD.points, 0);
  IF v_base_delta <= 0 THEN RETURN NEW; END IF;

  SELECT COALESCE(MAX(b.multiplier), 1)
  INTO v_multiplier
  FROM public.user_xp_boosts b
  WHERE b.user_id = NEW.id
    AND b.starts_at <= now()
    AND b.expires_at > now();

  IF v_multiplier <= 1 THEN RETURN NEW; END IF;

  v_bonus := ROUND(v_base_delta * (v_multiplier - 1))::integer;
  IF v_bonus > 0 THEN
    NEW.points := COALESCE(OLD.points, 0) + v_base_delta + v_bonus;
    INSERT INTO public.user_xp_boost_bonus_events (user_id, bonus_points)
    VALUES (NEW.id, v_bonus);
  END IF;
  RETURN NEW;
END;
$$;

-- Never inflate monthly_points with traded XP.
CREATE OR REPLACE FUNCTION public.sync_monthly_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  old_pts integer := COALESCE(OLD.points, 0);
  new_pts integer := COALESCE(NEW.points, 0);
  delta integer := 0;
BEGIN
  IF COALESCE(current_setting('app.points_event_type', true), '') IN ('trade_in', 'trade_out') THEN
    RETURN NEW;
  END IF;

  IF NEW.points IS DISTINCT FROM OLD.points THEN
    delta := new_pts - old_pts;
    IF delta > 0 THEN
      NEW.monthly_points := COALESCE(NEW.monthly_points, 0) + delta;
    ELSIF delta < 0 THEN
      NEW.monthly_points := GREATEST(0, COALESCE(NEW.monthly_points, 0) + delta);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- Do not unlock points-based badges from traded XP.
CREATE OR REPLACE FUNCTION public.tg_check_profile_badges()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP <> 'DELETE'
     AND COALESCE(current_setting('app.points_event_type', true), '') IN ('trade_in', 'trade_out') THEN
    RETURN NEW;
  END IF;

  BEGIN
    IF TG_OP = 'DELETE' THEN
      PERFORM public.check_and_award_badges(OLD.id);
      RETURN OLD;
    END IF;
    PERFORM public.check_and_award_badges(NEW.id);
    RETURN NEW;
  EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
  END;
END;
$$;

-- Add trade totals to get_point_history while keeping all existing fields intact.
CREATE OR REPLACE FUNCTION public.get_point_history(
  p_user_id uuid DEFAULT NULL,
  p_limit integer DEFAULT 50,
  p_offset integer DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target_user_id uuid;
  v_balance integer;
  v_earned bigint;
  v_deducted bigint;
  v_traded_in bigint;
  v_traded_out bigint;
  v_event_count bigint;
  v_events jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_target_user_id := COALESCE(p_user_id, auth.uid());
  IF v_target_user_id <> auth.uid() AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized to view this point history';
  END IF;

  SELECT COALESCE(p.points, 0)
  INTO v_balance
  FROM public.profiles AS p
  WHERE p.id = v_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;

  SELECT
    COALESCE(SUM(GREATEST(pt.delta, 0)), 0),
    COALESCE(SUM(GREATEST(-pt.delta, 0)), 0),
    COALESCE(SUM(GREATEST(pt.delta, 0)) FILTER (WHERE pt.event_type = 'trade_in'), 0),
    COALESCE(SUM(GREATEST(-pt.delta, 0)) FILTER (WHERE pt.event_type = 'trade_out'), 0),
    COUNT(*)
  INTO v_earned, v_deducted, v_traded_in, v_traded_out, v_event_count
  FROM public.point_transactions AS pt
  WHERE pt.user_id = v_target_user_id;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', page.id,
        'actor_id', page.actor_id,
        'delta', page.delta,
        'balance_after', page.balance_after,
        'event_type', page.event_type,
        'description', page.description,
        'created_at', page.created_at
      ) ORDER BY page.created_at DESC, page.id DESC
    ),
    '[]'::jsonb
  )
  INTO v_events
  FROM (
    SELECT pt.id, pt.actor_id, pt.delta, pt.balance_after, pt.event_type, pt.description, pt.created_at
    FROM public.point_transactions AS pt
    WHERE pt.user_id = v_target_user_id
    ORDER BY pt.created_at DESC, pt.id DESC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 50), 100))
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  ) AS page;

  RETURN jsonb_build_object(
    'user_id', v_target_user_id,
    'balance', v_balance,
    'earned', v_earned,
    'deducted', v_deducted,
    'traded_in', v_traded_in,
    'traded_out', v_traded_out,
    'event_count', v_event_count,
    'events', v_events
  );
END;
$$;
REVOKE ALL ON FUNCTION public.get_point_history(uuid, integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_point_history(uuid, integer, integer) TO authenticated;

-- ----------------------------------------------------------------------------
-- 2. Ensure prerequisite PK constraints exist (safe on restored DBs) & create tables
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.user_xp_purchases'::regclass
      AND contype = 'p'
  ) THEN
    ALTER TABLE public.user_xp_purchases ADD CONSTRAINT user_xp_purchases_pkey PRIMARY KEY (id);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.xp_shop_items'::regclass
      AND contype = 'p'
  ) THEN
    IF EXISTS (
      SELECT 1 FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'public' AND c.relname = 'xp_shop_items_key_unique_idx'
    ) THEN
      ALTER TABLE public.xp_shop_items
        ADD CONSTRAINT xp_shop_items_pkey PRIMARY KEY USING INDEX xp_shop_items_key_unique_idx;
    ELSE
      ALTER TABLE public.xp_shop_items ADD CONSTRAINT xp_shop_items_pkey PRIMARY KEY (key);
    END IF;
  END IF;
END;
$$;

CREATE TABLE IF NOT EXISTS public.friend_trades (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  initiator_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled', 'expired')),
  offered_xp integer NOT NULL DEFAULT 0 CHECK (offered_xp >= 0),
  requested_xp integer NOT NULL DEFAULT 0 CHECK (requested_xp >= 0),
  message text CHECK (message IS NULL OR char_length(message) <= 160),
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '72 hours'),
  responded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT friend_trades_distinct_users CHECK (initiator_id <> recipient_id)
);

CREATE INDEX IF NOT EXISTS idx_friend_trades_recipient
  ON public.friend_trades (recipient_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_friend_trades_initiator
  ON public.friend_trades (initiator_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_friend_trades_pending_expiry
  ON public.friend_trades (expires_at)
  WHERE status = 'pending';

CREATE TABLE IF NOT EXISTS public.friend_trade_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trade_id uuid NOT NULL REFERENCES public.friend_trades(id) ON DELETE CASCADE,
  side text NOT NULL CHECK (side IN ('offered', 'requested')),
  owner_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  purchase_id uuid NOT NULL REFERENCES public.user_xp_purchases(id) ON DELETE CASCADE,
  item_key text NOT NULL REFERENCES public.xp_shop_items(key) ON DELETE CASCADE,
  UNIQUE (trade_id, purchase_id)
);

CREATE INDEX IF NOT EXISTS idx_friend_trade_items_trade
  ON public.friend_trade_items (trade_id);
CREATE INDEX IF NOT EXISTS idx_friend_trade_items_purchase
  ON public.friend_trade_items (purchase_id);

DROP TRIGGER IF EXISTS trg_friend_trades_updated_at ON public.friend_trades;
CREATE TRIGGER trg_friend_trades_updated_at
  BEFORE UPDATE ON public.friend_trades
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.friend_trades ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_trade_items ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.friend_trades FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.friend_trade_items FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.friend_trades TO authenticated;
GRANT SELECT ON public.friend_trade_items TO authenticated;
GRANT ALL ON public.friend_trades TO service_role;
GRANT ALL ON public.friend_trade_items TO service_role;

DROP POLICY IF EXISTS friend_trades_read_participant_or_staff ON public.friend_trades;
CREATE POLICY friend_trades_read_participant_or_staff
  ON public.friend_trades FOR SELECT TO authenticated
  USING (
    initiator_id = auth.uid()
    OR recipient_id = auth.uid()
    OR public.is_staff_or_admin(auth.uid())
  );

DROP POLICY IF EXISTS friend_trade_items_read_participant_or_staff ON public.friend_trade_items;
CREATE POLICY friend_trade_items_read_participant_or_staff
  ON public.friend_trade_items FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.friend_trades t
      WHERE t.id = friend_trade_items.trade_id
        AND (
          t.initiator_id = auth.uid()
          OR t.recipient_id = auth.uid()
          OR public.is_staff_or_admin(auth.uid())
        )
    )
  );

-- ----------------------------------------------------------------------------
-- 3. Internal helpers
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._are_accepted_friends(p_a uuid, p_b uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.friendships f
    WHERE f.status = 'accepted'
      AND (
        (f.requester_id = p_a AND f.addressee_id = p_b)
        OR (f.requester_id = p_b AND f.addressee_id = p_a)
      )
  );
$$;
REVOKE ALL ON FUNCTION public._are_accepted_friends(uuid, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public._friend_display_name(p_user_id uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    NULLIF(btrim(concat_ws(' ', p.first_name, p.last_name)), ''),
    'Friend'
  )
  FROM public.profiles p
  WHERE p.id = p_user_id;
$$;
REVOKE ALL ON FUNCTION public._friend_display_name(uuid) FROM PUBLIC, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. Client RPCs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.friend_trade_list_friends()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_result jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', p.id,
        'first_name', p.first_name,
        'last_name', p.last_name,
        'student_class', p.student_class,
        'avatar_url', p.avatar_url
      )
      ORDER BY p.first_name NULLS LAST, p.last_name NULLS LAST, p.id
    ),
    '[]'::jsonb
  )
  INTO v_result
  FROM public.profiles p
  WHERE p.id <> v_user
    AND p.role = 'student'
    AND p.is_approved = true
    AND public._are_accepted_friends(v_user, p.id);

  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.friend_trade_list_friends() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.friend_trade_list_friends() TO authenticated;

CREATE OR REPLACE FUNCTION public.friend_trade_get_tradable_items(
  p_owner_id uuid DEFAULT NULL,
  p_counterparty_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_owner uuid;
  v_check_target uuid;
  v_result jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  v_owner := COALESCE(p_owner_id, v_user);

  IF v_owner <> v_user AND NOT public._are_accepted_friends(v_user, v_owner) THEN
    RAISE EXCEPTION 'You can only view tradable items for accepted friends.';
  END IF;

  IF p_counterparty_id IS NOT NULL AND p_counterparty_id <> v_user
     AND NOT public._are_accepted_friends(v_user, p_counterparty_id) THEN
    RAISE EXCEPTION 'Selected recipient is not an accepted friend.';
  END IF;

  -- When browsing your own items, check duplicates against p_counterparty_id.
  -- When browsing a friend's items, check duplicates against the caller.
  v_check_target := CASE WHEN v_owner = v_user THEN p_counterparty_id ELSE v_user END;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'purchase_id', up.id,
        'item_key', i.key,
        'name', i.name,
        'category', i.category,
        'cosmetic_slot', COALESCE(i.cosmetic_slot, i.category),
        'rarity', i.rarity,
        'cost_xp', i.cost_xp,
        'seasonal_note', i.seasonal_note,
        'equipped', (
          i.key = op.active_frame
          OR i.key = op.active_title
          OR i.key = op.active_name_style
          OR COALESCE(op.active_cosmetics, '{}'::jsonb)->>COALESCE(i.cosmetic_slot, i.category) = i.key
        ),
        'in_pending_trade', EXISTS (
          SELECT 1
          FROM public.friend_trade_items ti
          JOIN public.friend_trades t ON t.id = ti.trade_id
          WHERE ti.purchase_id = up.id
            AND t.status = 'pending'
            AND t.expires_at > now()
        ),
        'already_owned_by_target', CASE
          WHEN v_check_target IS NULL THEN false
          ELSE EXISTS (
            SELECT 1 FROM public.user_xp_purchases tp
            WHERE tp.user_id = v_check_target
              AND tp.item_key = i.key
          )
        END
      )
      ORDER BY
        CASE i.rarity
          WHEN 'legendary' THEN 5
          WHEN 'epic' THEN 4
          WHEN 'rare' THEN 3
          WHEN 'common' THEN 2
          ELSE 1
        END DESC,
        i.name ASC
    ),
    '[]'::jsonb
  )
  INTO v_result
  FROM public.user_xp_purchases up
  JOIN public.xp_shop_items i ON i.key = up.item_key
  JOIN public.profiles op ON op.id = up.user_id
  WHERE up.user_id = v_owner
    AND i.category NOT IN ('perk', 'xp_boost');

  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.friend_trade_get_tradable_items(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.friend_trade_get_tradable_items(uuid, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.friend_trade_list(
  p_scope text DEFAULT 'all',
  p_limit integer DEFAULT 40
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_daily_used integer := 0;
  v_incoming_pending integer := 0;
  v_trades jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  -- Lazily expire overdue pending trades for this caller.
  UPDATE public.friend_trades
  SET status = 'expired',
      updated_at = now()
  WHERE status = 'pending'
    AND expires_at <= now()
    AND (initiator_id = v_user OR recipient_id = v_user);

  SELECT COUNT(*)::integer INTO v_daily_used
  FROM public.friend_trades t
  WHERE t.status = 'accepted'
    AND (t.initiator_id = v_user OR t.recipient_id = v_user)
    AND (t.responded_at AT TIME ZONE 'Asia/Kolkata')::date = v_today;

  SELECT COUNT(*)::integer INTO v_incoming_pending
  FROM public.friend_trades t
  WHERE t.status = 'pending'
    AND t.recipient_id = v_user;

  SELECT COALESCE(
    jsonb_agg(row_data ORDER BY created_at DESC, id DESC),
    '[]'::jsonb
  )
  INTO v_trades
  FROM (
    SELECT
      t.id,
      t.created_at,
      jsonb_build_object(
        'id', t.id,
        'initiator_id', t.initiator_id,
        'recipient_id', t.recipient_id,
        'initiator_name', COALESCE(NULLIF(btrim(concat_ws(' ', pi.first_name, pi.last_name)), ''), 'Student'),
        'initiator_class', pi.student_class,
        'initiator_avatar', pi.avatar_url,
        'recipient_name', COALESCE(NULLIF(btrim(concat_ws(' ', pr.first_name, pr.last_name)), ''), 'Student'),
        'recipient_class', pr.student_class,
        'recipient_avatar', pr.avatar_url,
        'direction', CASE WHEN t.recipient_id = v_user THEN 'incoming' ELSE 'outgoing' END,
        'is_gift', (
          t.requested_xp = 0
          AND NOT EXISTS (
            SELECT 1 FROM public.friend_trade_items ti
            WHERE ti.trade_id = t.id AND ti.side = 'requested'
          )
        ),
        'status', t.status,
        'offered_xp', t.offered_xp,
        'requested_xp', t.requested_xp,
        'message', t.message,
        'expires_at', t.expires_at,
        'responded_at', t.responded_at,
        'created_at', t.created_at,
        'offered_items', COALESCE((
          SELECT jsonb_agg(
            jsonb_build_object(
              'purchase_id', ti.purchase_id,
              'item_key', i.key,
              'name', i.name,
              'category', i.category,
              'cosmetic_slot', COALESCE(i.cosmetic_slot, i.category),
              'rarity', i.rarity,
              'cost_xp', i.cost_xp
            )
            ORDER BY i.name
          )
          FROM public.friend_trade_items ti
          JOIN public.xp_shop_items i ON i.key = ti.item_key
          WHERE ti.trade_id = t.id AND ti.side = 'offered'
        ), '[]'::jsonb),
        'requested_items', COALESCE((
          SELECT jsonb_agg(
            jsonb_build_object(
              'purchase_id', ti.purchase_id,
              'item_key', i.key,
              'name', i.name,
              'category', i.category,
              'cosmetic_slot', COALESCE(i.cosmetic_slot, i.category),
              'rarity', i.rarity,
              'cost_xp', i.cost_xp
            )
            ORDER BY i.name
          )
          FROM public.friend_trade_items ti
          JOIN public.xp_shop_items i ON i.key = ti.item_key
          WHERE ti.trade_id = t.id AND ti.side = 'requested'
        ), '[]'::jsonb)
      ) AS row_data
    FROM public.friend_trades t
    JOIN public.profiles pi ON pi.id = t.initiator_id
    JOIN public.profiles pr ON pr.id = t.recipient_id
    WHERE (t.initiator_id = v_user OR t.recipient_id = v_user)
      AND (
        COALESCE(p_scope, 'all') = 'all'
        OR (p_scope = 'incoming' AND t.recipient_id = v_user AND t.status = 'pending')
        OR (p_scope = 'outgoing' AND t.initiator_id = v_user AND t.status = 'pending')
        OR (p_scope = 'history' AND t.status <> 'pending')
      )
    ORDER BY t.created_at DESC, t.id DESC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 40), 100))
  ) sub;

  RETURN jsonb_build_object(
    'trades', v_trades,
    'incoming_pending', v_incoming_pending,
    'daily_used', v_daily_used,
    'daily_limit', 5,
    'max_xp_per_side', 1000,
    'max_items_per_side', 3
  );
END;
$$;
REVOKE ALL ON FUNCTION public.friend_trade_list(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.friend_trade_list(text, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.friend_trade_create(
  p_recipient_id uuid,
  p_offered_xp integer DEFAULT 0,
  p_requested_xp integer DEFAULT 0,
  p_offered_purchase_ids uuid[] DEFAULT ARRAY[]::uuid[],
  p_requested_purchase_ids uuid[] DEFAULT ARRAY[]::uuid[],
  p_message text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_offered_xp integer := COALESCE(p_offered_xp, 0);
  v_requested_xp integer := COALESCE(p_requested_xp, 0);
  v_offered_ids uuid[];
  v_requested_ids uuid[];
  v_msg text := NULLIF(btrim(COALESCE(p_message, '')), '');
  v_my_points integer := 0;
  v_my_daily integer := 0;
  v_their_daily integer := 0;
  v_trade_id uuid;
  v_pid uuid;
  v_key text;
  v_cat text;
  v_owner uuid;
  v_seen_offered_keys text[] := ARRAY[]::text[];
  v_seen_requested_keys text[] := ARRAY[]::text[];
  v_all_pids uuid[];
  v_sender_name text;
  v_is_gift boolean;
  v_max_xp constant integer := 1000;
  v_max_items constant integer := 3;
  v_daily_limit constant integer := 5;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF p_recipient_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Choose a friend to trade with.');
  END IF;
  IF p_recipient_id = v_user THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You cannot trade with yourself.');
  END IF;

  -- Deduplicate incoming arrays while stripping NULLs.
  SELECT COALESCE(array_agg(DISTINCT x), ARRAY[]::uuid[])
  INTO v_offered_ids
  FROM unnest(COALESCE(p_offered_purchase_ids, ARRAY[]::uuid[])) AS x
  WHERE x IS NOT NULL;

  SELECT COALESCE(array_agg(DISTINCT x), ARRAY[]::uuid[])
  INTO v_requested_ids
  FROM unnest(COALESCE(p_requested_purchase_ids, ARRAY[]::uuid[])) AS x
  WHERE x IS NOT NULL;

  IF v_offered_xp < 0 OR v_requested_xp < 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'XP amounts must be 0 or greater.');
  END IF;
  IF v_offered_xp > v_max_xp OR v_requested_xp > v_max_xp THEN
    RETURN jsonb_build_object('ok', false, 'error', format('Maximum %s XP per side in a single trade.', v_max_xp));
  END IF;
  IF COALESCE(array_length(v_offered_ids, 1), 0) > v_max_items
     OR COALESCE(array_length(v_requested_ids, 1), 0) > v_max_items THEN
    RETURN jsonb_build_object('ok', false, 'error', format('Maximum %s cosmetic items per side in a single trade.', v_max_items));
  END IF;
  IF v_offered_xp = 0 AND v_requested_xp = 0
     AND COALESCE(array_length(v_offered_ids, 1), 0) = 0
     AND COALESCE(array_length(v_requested_ids, 1), 0) = 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Add at least some XP or a cosmetic item to trade.');
  END IF;
  IF v_msg IS NOT NULL AND char_length(v_msg) > 160 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Trade note must be 160 characters or fewer.');
  END IF;

  -- Ensure both users are approved students and accepted mutual friends.
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = v_user AND role = 'student' AND is_approved = true
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Only approved student accounts can trade.');
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = p_recipient_id AND role = 'student' AND is_approved = true
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You can only trade with approved student friends.');
  END IF;
  IF NOT public._are_accepted_friends(v_user, p_recipient_id) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You can only trade with accepted friends.');
  END IF;

  -- Expire any overdue pending trades involving either participant.
  UPDATE public.friend_trades
  SET status = 'expired',
      updated_at = now()
  WHERE status = 'pending'
    AND expires_at <= now()
    AND (initiator_id IN (v_user, p_recipient_id) OR recipient_id IN (v_user, p_recipient_id));

  -- Check daily accepted trade caps early.
  SELECT COUNT(*)::integer INTO v_my_daily
  FROM public.friend_trades t
  WHERE t.status = 'accepted'
    AND (t.initiator_id = v_user OR t.recipient_id = v_user)
    AND (t.responded_at AT TIME ZONE 'Asia/Kolkata')::date = v_today;
  IF v_my_daily >= v_daily_limit THEN
    RETURN jsonb_build_object('ok', false, 'error', format('You have reached the daily limit of %s completed trades.', v_daily_limit));
  END IF;

  SELECT COUNT(*)::integer INTO v_their_daily
  FROM public.friend_trades t
  WHERE t.status = 'accepted'
    AND (t.initiator_id = p_recipient_id OR t.recipient_id = p_recipient_id)
    AND (t.responded_at AT TIME ZONE 'Asia/Kolkata')::date = v_today;
  IF v_their_daily >= v_daily_limit THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Your friend has reached their daily trade limit. Try again tomorrow.');
  END IF;

  -- Avoid spamming a friend with dozens of open offers.
  IF (
    SELECT COUNT(*) FROM public.friend_trades
    WHERE initiator_id = v_user AND recipient_id = p_recipient_id AND status = 'pending'
  ) >= 5 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You already have 5 pending offers with this friend.');
  END IF;

  -- Check caller's current XP balance if offering XP.
  SELECT COALESCE(points, 0) INTO v_my_points FROM public.profiles WHERE id = v_user;
  IF v_offered_xp > v_my_points THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP for this offer.');
  END IF;

  -- Lock all referenced purchase IDs in sorted order to prevent item double-offering races.
  SELECT COALESCE(array_agg(x ORDER BY x), ARRAY[]::uuid[])
  INTO v_all_pids
  FROM unnest(v_offered_ids || v_requested_ids) AS x;

  FOREACH v_pid IN ARRAY v_all_pids LOOP
    PERFORM pg_advisory_xact_lock(hashtextextended('trade_purchase:' || v_pid::text, 913));
  END LOOP;

  -- Validate offered items.
  FOREACH v_pid IN ARRAY v_offered_ids LOOP
    SELECT up.user_id, up.item_key, i.category
    INTO v_owner, v_key, v_cat
    FROM public.user_xp_purchases up
    JOIN public.xp_shop_items i ON i.key = up.item_key
    WHERE up.id = v_pid;

    IF NOT FOUND OR v_owner <> v_user THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You can only offer items you currently own.');
    END IF;
    IF v_cat IN ('perk', 'xp_boost') THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Perks and XP boosts cannot be traded.');
    END IF;
    IF v_key = ANY(v_seen_offered_keys) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You cannot offer two copies of the same item.');
    END IF;
    IF EXISTS (
      SELECT 1 FROM public.user_xp_purchases
      WHERE user_id = p_recipient_id AND item_key = v_key
    ) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Your friend already owns one of the items you offered.');
    END IF;
    IF EXISTS (
      SELECT 1
      FROM public.friend_trade_items ti
      JOIN public.friend_trades t ON t.id = ti.trade_id
      WHERE ti.purchase_id = v_pid
        AND t.status = 'pending'
        AND t.expires_at > now()
    ) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'One of your offered items is already reserved in another pending trade.');
    END IF;
    v_seen_offered_keys := array_append(v_seen_offered_keys, v_key);
  END LOOP;

  -- Validate requested items.
  FOREACH v_pid IN ARRAY v_requested_ids LOOP
    SELECT up.user_id, up.item_key, i.category
    INTO v_owner, v_key, v_cat
    FROM public.user_xp_purchases up
    JOIN public.xp_shop_items i ON i.key = up.item_key
    WHERE up.id = v_pid;

    IF NOT FOUND OR v_owner <> p_recipient_id THEN
      RETURN jsonb_build_object('ok', false, 'error', 'One of the requested items is no longer owned by your friend.');
    END IF;
    IF v_cat IN ('perk', 'xp_boost') THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Perks and XP boosts cannot be traded.');
    END IF;
    IF v_key = ANY(v_seen_requested_keys) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You cannot request two copies of the same item.');
    END IF;
    IF EXISTS (
      SELECT 1 FROM public.user_xp_purchases
      WHERE user_id = v_user AND item_key = v_key
    ) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'You already own one of the items you requested.');
    END IF;
    IF EXISTS (
      SELECT 1
      FROM public.friend_trade_items ti
      JOIN public.friend_trades t ON t.id = ti.trade_id
      WHERE ti.purchase_id = v_pid
        AND t.status = 'pending'
        AND t.expires_at > now()
    ) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'One of your friend''s items is already reserved in another pending trade.');
    END IF;
    v_seen_requested_keys := array_append(v_seen_requested_keys, v_key);
  END LOOP;

  INSERT INTO public.friend_trades (
    initiator_id, recipient_id, offered_xp, requested_xp, message
  ) VALUES (
    v_user, p_recipient_id, v_offered_xp, v_requested_xp, v_msg
  )
  RETURNING id INTO v_trade_id;

  FOREACH v_pid IN ARRAY v_offered_ids LOOP
    INSERT INTO public.friend_trade_items (trade_id, side, owner_id, purchase_id, item_key)
    SELECT v_trade_id, 'offered', up.user_id, up.id, up.item_key
    FROM public.user_xp_purchases up
    WHERE up.id = v_pid;
  END LOOP;

  FOREACH v_pid IN ARRAY v_requested_ids LOOP
    INSERT INTO public.friend_trade_items (trade_id, side, owner_id, purchase_id, item_key)
    SELECT v_trade_id, 'requested', up.user_id, up.id, up.item_key
    FROM public.user_xp_purchases up
    WHERE up.id = v_pid;
  END LOOP;

  v_sender_name := public._friend_display_name(v_user);
  v_is_gift := (v_requested_xp = 0 AND COALESCE(array_length(v_requested_ids, 1), 0) = 0);

  PERFORM public.notify_user(
    p_recipient_id,
    CASE WHEN v_is_gift THEN 'New gift from ' || v_sender_name ELSE 'New trade offer from ' || v_sender_name END,
    CASE WHEN v_is_gift
      THEN format('%s sent you a gift offer in the XP Shop.', v_sender_name)
      ELSE format('%s sent you a trade offer. Open XP Shop → Trades or Points History to review.', v_sender_name)
    END,
    'info'
  );

  RETURN jsonb_build_object('ok', true, 'trade_id', v_trade_id, 'is_gift', v_is_gift);
END;
$$;
REVOKE ALL ON FUNCTION public.friend_trade_create(uuid, integer, integer, uuid[], uuid[], text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.friend_trade_create(uuid, integer, integer, uuid[], uuid[], text) TO authenticated;

CREATE OR REPLACE FUNCTION public.friend_trade_respond(
  p_trade_id uuid,
  p_action text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_trade public.friend_trades%ROWTYPE;
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_daily_limit constant integer := 5;
  v_init_points integer := 0;
  v_recip_points integer := 0;
  v_init_daily integer := 0;
  v_recip_daily integer := 0;
  v_init_name text;
  v_recip_name text;
  v_item record;
  v_from uuid;
  v_to uuid;
  v_slot text;
  v_current_owner uuid;
  v_cat text;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF p_action NOT IN ('accept', 'decline', 'cancel') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Invalid trade action.');
  END IF;

  SELECT * INTO v_trade
  FROM public.friend_trades
  WHERE id = p_trade_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Trade not found.');
  END IF;

  IF v_user <> v_trade.initiator_id AND v_user <> v_trade.recipient_id THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not authorized for this trade.');
  END IF;

  IF v_trade.status <> 'pending' THEN
    RETURN jsonb_build_object('ok', false, 'error', format('This trade is already %s.', v_trade.status));
  END IF;

  IF v_trade.expires_at <= now() THEN
    UPDATE public.friend_trades SET status = 'expired', updated_at = now() WHERE id = v_trade.id;
    RETURN jsonb_build_object('ok', false, 'error', 'This trade offer has expired.');
  END IF;

  IF p_action = 'cancel' THEN
    IF v_user <> v_trade.initiator_id THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Only the sender can cancel this trade.');
    END IF;
    UPDATE public.friend_trades
    SET status = 'cancelled', responded_at = now(), updated_at = now()
    WHERE id = v_trade.id;
    v_init_name := public._friend_display_name(v_trade.initiator_id);
    PERFORM public.notify_user(
      v_trade.recipient_id,
      'Trade cancelled',
      format('%s cancelled their trade offer.', v_init_name),
      'info'
    );
    RETURN jsonb_build_object('ok', true, 'status', 'cancelled');
  END IF;

  IF p_action = 'decline' THEN
    IF v_user <> v_trade.recipient_id THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Only the recipient can decline this trade.');
    END IF;
    UPDATE public.friend_trades
    SET status = 'declined', responded_at = now(), updated_at = now()
    WHERE id = v_trade.id;
    v_recip_name := public._friend_display_name(v_trade.recipient_id);
    PERFORM public.notify_user(
      v_trade.initiator_id,
      'Trade declined',
      format('%s declined your trade offer.', v_recip_name),
      'info'
    );
    RETURN jsonb_build_object('ok', true, 'status', 'declined');
  END IF;

  -- Action = 'accept'
  IF v_user <> v_trade.recipient_id THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Only the recipient can accept this trade.');
  END IF;

  IF NOT public._are_accepted_friends(v_trade.initiator_id, v_trade.recipient_id) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You must still be accepted friends to complete this trade.');
  END IF;

  -- Lock both profiles in deterministic UUID order to avoid deadlocks.
  PERFORM 1
  FROM public.profiles
  WHERE id IN (v_trade.initiator_id, v_trade.recipient_id)
  ORDER BY id
  FOR UPDATE;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = v_trade.initiator_id AND role = 'student' AND is_approved = true
  ) OR NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = v_trade.recipient_id AND role = 'student' AND is_approved = true
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Both accounts must be approved students to complete this trade.');
  END IF;

  -- Enforce daily accepted trade limit for both users.
  SELECT COUNT(*)::integer INTO v_init_daily
  FROM public.friend_trades t
  WHERE t.status = 'accepted'
    AND (t.initiator_id = v_trade.initiator_id OR t.recipient_id = v_trade.initiator_id)
    AND (t.responded_at AT TIME ZONE 'Asia/Kolkata')::date = v_today;

  SELECT COUNT(*)::integer INTO v_recip_daily
  FROM public.friend_trades t
  WHERE t.status = 'accepted'
    AND (t.initiator_id = v_trade.recipient_id OR t.recipient_id = v_trade.recipient_id)
    AND (t.responded_at AT TIME ZONE 'Asia/Kolkata')::date = v_today;

  IF v_init_daily >= v_daily_limit OR v_recip_daily >= v_daily_limit THEN
    RETURN jsonb_build_object('ok', false, 'error', format('Daily limit of %s completed trades reached by one of the participants.', v_daily_limit));
  END IF;

  SELECT COALESCE(points, 0) INTO v_init_points FROM public.profiles WHERE id = v_trade.initiator_id;
  SELECT COALESCE(points, 0) INTO v_recip_points FROM public.profiles WHERE id = v_trade.recipient_id;

  IF v_trade.offered_xp > v_init_points THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Your friend no longer has enough XP to complete this trade.');
  END IF;
  IF v_trade.requested_xp > v_recip_points THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You do not have enough XP to accept this trade.');
  END IF;

  -- Lock all involved purchases in deterministic order.
  PERFORM 1
  FROM public.user_xp_purchases up
  JOIN public.friend_trade_items ti ON ti.purchase_id = up.id
  WHERE ti.trade_id = v_trade.id
  ORDER BY up.id
  FOR UPDATE;

  -- Re-validate every item before applying any mutation.
  FOR v_item IN
    SELECT ti.side, ti.owner_id, ti.purchase_id, ti.item_key, i.category, i.cosmetic_slot
    FROM public.friend_trade_items ti
    JOIN public.xp_shop_items i ON i.key = ti.item_key
    WHERE ti.trade_id = v_trade.id
    ORDER BY ti.purchase_id
  LOOP
    v_from := CASE WHEN v_item.side = 'offered' THEN v_trade.initiator_id ELSE v_trade.recipient_id END;
    v_to := CASE WHEN v_item.side = 'offered' THEN v_trade.recipient_id ELSE v_trade.initiator_id END;

    SELECT up.user_id, i.category
    INTO v_current_owner, v_cat
    FROM public.user_xp_purchases up
    JOIN public.xp_shop_items i ON i.key = up.item_key
    WHERE up.id = v_item.purchase_id;

    IF NOT FOUND OR v_current_owner <> v_from THEN
      RETURN jsonb_build_object('ok', false, 'error', 'One of the items in this trade is no longer owned by the sender.');
    END IF;
    IF v_cat IN ('perk', 'xp_boost') THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Perks and XP boosts cannot be traded.');
    END IF;
    IF EXISTS (
      SELECT 1 FROM public.user_xp_purchases
      WHERE user_id = v_to AND item_key = v_item.item_key
    ) THEN
      RETURN jsonb_build_object('ok', false, 'error', 'One of the participants already owns a cosmetic in this trade.');
    END IF;
  END LOOP;

  v_init_name := public._friend_display_name(v_trade.initiator_id);
  v_recip_name := public._friend_display_name(v_trade.recipient_id);

  -- Apply XP transfers with dedicated trade event types so rankings stay fair.
  IF v_trade.offered_xp > 0 THEN
    PERFORM set_config('app.points_event_type', 'trade_out', true);
    PERFORM set_config('app.points_reason', format('Trade sent to %s', v_recip_name), true);
    UPDATE public.profiles SET points = COALESCE(points, 0) - v_trade.offered_xp WHERE id = v_trade.initiator_id;

    PERFORM set_config('app.points_event_type', 'trade_in', true);
    PERFORM set_config('app.points_reason', format('Trade received from %s', v_init_name), true);
    UPDATE public.profiles SET points = COALESCE(points, 0) + v_trade.offered_xp WHERE id = v_trade.recipient_id;
  END IF;

  IF v_trade.requested_xp > 0 THEN
    PERFORM set_config('app.points_event_type', 'trade_out', true);
    PERFORM set_config('app.points_reason', format('Trade sent to %s', v_init_name), true);
    UPDATE public.profiles SET points = COALESCE(points, 0) - v_trade.requested_xp WHERE id = v_trade.recipient_id;

    PERFORM set_config('app.points_event_type', 'trade_in', true);
    PERFORM set_config('app.points_reason', format('Trade received from %s', v_recip_name), true);
    UPDATE public.profiles SET points = COALESCE(points, 0) + v_trade.requested_xp WHERE id = v_trade.initiator_id;
  END IF;

  -- Clear transaction-local GUCs so subsequent updates use defaults.
  PERFORM set_config('app.points_event_type', '', true);
  PERFORM set_config('app.points_reason', '', true);

  -- Transfer cosmetic ownership and unequip from the previous owner if worn.
  FOR v_item IN
    SELECT ti.side, ti.purchase_id, ti.item_key, i.category, i.cosmetic_slot
    FROM public.friend_trade_items ti
    JOIN public.xp_shop_items i ON i.key = ti.item_key
    WHERE ti.trade_id = v_trade.id
    ORDER BY ti.purchase_id
  LOOP
    v_from := CASE WHEN v_item.side = 'offered' THEN v_trade.initiator_id ELSE v_trade.recipient_id END;
    v_to := CASE WHEN v_item.side = 'offered' THEN v_trade.recipient_id ELSE v_trade.initiator_id END;
    v_slot := COALESCE(v_item.cosmetic_slot, v_item.category);

    UPDATE public.user_xp_purchases
    SET user_id = v_to
    WHERE id = v_item.purchase_id;

    IF NOT EXISTS (
      SELECT 1 FROM public.user_xp_purchases
      WHERE user_id = v_from AND item_key = v_item.item_key
    ) THEN
      UPDATE public.profiles
      SET active_frame = CASE WHEN active_frame = v_item.item_key THEN NULL ELSE active_frame END,
          active_title = CASE WHEN active_title = v_item.item_key THEN NULL ELSE active_title END,
          active_name_style = CASE WHEN active_name_style = v_item.item_key THEN NULL ELSE active_name_style END,
          active_cosmetics = CASE
            WHEN COALESCE(active_cosmetics, '{}'::jsonb)->>v_slot = v_item.item_key
            THEN COALESCE(active_cosmetics, '{}'::jsonb) - v_slot
            ELSE COALESCE(active_cosmetics, '{}'::jsonb)
          END
      WHERE id = v_from;
    END IF;
  END LOOP;

  UPDATE public.friend_trades
  SET status = 'accepted',
      responded_at = now(),
      updated_at = now()
  WHERE id = v_trade.id;

  PERFORM public.notify_user(
    v_trade.initiator_id,
    'Trade accepted!',
    format('%s accepted your trade offer.', v_recip_name),
    'success'
  );
  PERFORM public.notify_user(
    v_trade.recipient_id,
    'Trade complete!',
    format('You completed a trade with %s. Check your inventory and points history.', v_init_name),
    'success'
  );

  RETURN jsonb_build_object('ok', true, 'status', 'accepted');
END;
$$;
REVOKE ALL ON FUNCTION public.friend_trade_respond(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.friend_trade_respond(uuid, text) TO authenticated;
