-- Friend trading invariants.
-- Run as a database owner (SQL editor or psql). The script wraps work in a
-- transaction and ROLLBACKs so it does not leave rows behind.

begin;

create extension if not exists pgcrypto;

create or replace function pg_temp.ft_login(p_uid uuid)
returns void
language plpgsql
as $$
begin
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', p_uid, 'role', 'authenticated')::text,
    true
  );
end;
$$;

create or replace function pg_temp.ft_make_user(p_email text, p_role text, p_points int default 500)
returns uuid
language plpgsql
as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
  ) values (
    '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
    p_email, crypt('trade-test', gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(),
    '', '', '', ''
  );
  insert into public.profiles (id, first_name, last_name, email, role, is_approved, points)
  values (v_id, initcap(p_role), 'Trader', p_email, p_role, true, p_points)
  on conflict (id) do update set role = excluded.role, is_approved = true, points = excluded.points;
  return v_id;
end;
$$;

do $$
declare
  v_admin uuid;
  v_s1 uuid;
  v_s2 uuid;
  v_s3 uuid;
  v_item1 text;
  v_item2 text;
  v_p1 uuid;
  v_p2 uuid;
  v_perk_key text;
  v_perk_purchase uuid;
  v_res jsonb;
  v_trade_id uuid;
  v_trade_id2 uuid;
  v_earned_before bigint;
  v_earned_after bigint;
  v_analytics_before jsonb;
  v_analytics_after jsonb;
  v_bal1 int;
  v_bal2 int;
  v_owner uuid;
  v_frame text;
  v_i int;
begin
  v_admin := pg_temp.ft_make_user('ft-admin@example.invalid', 'admin', 0);
  v_s1 := pg_temp.ft_make_user('ft-s1@example.invalid', 'student', 1000);
  v_s2 := pg_temp.ft_make_user('ft-s2@example.invalid', 'student', 1000);
  v_s3 := pg_temp.ft_make_user('ft-s3@example.invalid', 'student', 1000);

  -- Pick two distinct cosmetic items and one perk/boost item from the catalog.
  select key into v_item1 from public.xp_shop_items where category = 'frame' order by sort_order limit 1;
  select key into v_item2 from public.xp_shop_items where category = 'title' order by sort_order limit 1;
  select key into v_perk_key from public.xp_shop_items where category in ('perk', 'xp_boost') order by sort_order limit 1;
  assert v_item1 is not null and v_item2 is not null, 'Catalog must contain at least one frame and one title';

  insert into public.friendships (requester_id, addressee_id, status)
  values (v_s1, v_s2, 'accepted');

  -- Give s1 item1 (equipped as active_frame + active_cosmetics) and s2 item2.
  insert into public.user_xp_purchases (user_id, item_key, cost_xp)
  values (v_s1, v_item1, 150) returning id into v_p1;
  update public.profiles
  set active_frame = v_item1,
      active_cosmetics = jsonb_build_object('frame', v_item1)
  where id = v_s1;

  insert into public.user_xp_purchases (user_id, item_key, cost_xp)
  values (v_s2, v_item2, 120) returning id into v_p2;

  if v_perk_key is not null then
    insert into public.user_xp_purchases (user_id, item_key, cost_xp)
    values (v_s1, v_perk_key, 100) returning id into v_perk_purchase;
  end if;

  -- Snapshot analytics before trades.
  perform pg_temp.ft_login(v_admin);
  v_analytics_before := public.admin_xp_shop_analytics();

  -- 1. Self-trade rejected.
  perform pg_temp.ft_login(v_s1);
  v_res := public.friend_trade_create(v_s1, 50, 0, array[]::uuid[], array[]::uuid[], null);
  assert (v_res->>'ok')::boolean = false, 'Self-trade must fail';

  -- 2. Non-friend trade rejected.
  v_res := public.friend_trade_create(v_s3, 50, 0, array[]::uuid[], array[]::uuid[], null);
  assert (v_res->>'ok')::boolean = false, 'Non-friend trade must fail';

  -- 3. Perk/boost trade rejected.
  if v_perk_purchase is not null then
    v_res := public.friend_trade_create(v_s2, 0, 0, array[v_perk_purchase], array[]::uuid[], null);
    assert (v_res->>'ok')::boolean = false, 'Perk/boost trading must fail';
  end if;

  -- 4. XP-only gift executes atomically, ignores active 2x boost & monthly_points,
  --    and does NOT inflate earned XP leaderboard score.
  -- Give s2 an active 2x XP boost to verify traded XP is never doubled.
  insert into public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
  values (v_s2, 'boost_2x_custom', 2, now() - interval '5 minutes', now() + interval '1 hour', 0);

  select points into v_bal1 from public.profiles where id = v_s1;
  select points into v_bal2 from public.profiles where id = v_s2;
  v_earned_before := public.student_earned_xp(v_s2, 'lifetime');
  -- Track monthly_points separately to confirm traded XP does not inflate it.
  declare
    v_monthly_before int;
  begin
    select coalesce(monthly_points, 0) into v_monthly_before from public.profiles where id = v_s2;
    perform pg_temp.ft_login(v_s1);
    v_res := public.friend_trade_create(v_s2, 100, 0, array[]::uuid[], array[]::uuid[], 'Gift!');
    assert (v_res->>'ok')::boolean = true and (v_res->>'is_gift')::boolean = true, 'Gift creation must succeed';
    v_trade_id := (v_res->>'trade_id')::uuid;

    -- Third party cannot respond.
    perform pg_temp.ft_login(v_s3);
    v_res := public.friend_trade_respond(v_trade_id, 'accept');
    assert (v_res->>'ok')::boolean = false, 'Third party must not accept';

    -- Recipient accepts gift.
    perform pg_temp.ft_login(v_s2);
    v_res := public.friend_trade_respond(v_trade_id, 'accept');
    assert (v_res->>'ok')::boolean = true and v_res->>'status' = 'accepted', 'Gift accept must succeed';

    assert coalesce((select monthly_points from public.profiles where id = v_s2), 0) = v_monthly_before,
      'Traded XP must not inflate monthly_points';
  end;

  assert (select points from public.profiles where id = v_s1) = v_bal1 - 100,
    format('Expected s1=%s after gift', v_bal1 - 100);
  assert (select points from public.profiles where id = v_s2) = v_bal2 + 100,
    format('Expected s2=%s after gift (must not be doubled by 2x boost)', v_bal2 + 100);

  v_bal1 := v_bal1 - 100;
  v_bal2 := v_bal2 + 100;

  v_earned_after := public.student_earned_xp(v_s2, 'lifetime');
  assert v_earned_after = v_earned_before, format('Traded XP must not inflate student_earned_xp (%s vs %s)', v_earned_before, v_earned_after);

  -- Verify trade_in / trade_out rows exist in point_transactions.
  assert exists (
    select 1 from public.point_transactions
    where user_id = v_s1 and event_type = 'trade_out' and delta = -100
  ), 'Missing trade_out ledger entry';
  assert exists (
    select 1 from public.point_transactions
    where user_id = v_s2 and event_type = 'trade_in' and delta = 100
  ), 'Missing trade_in ledger entry';

  -- 5. Pending item reservation prevents double-offering; two-way item+XP swap transfers & unequips.
  perform pg_temp.ft_login(v_s1);
  v_res := public.friend_trade_create(v_s2, 50, 25, array[v_p1], array[v_p2], 'Swap!');
  assert (v_res->>'ok')::boolean = true, 'Swap creation must succeed';
  v_trade_id := (v_res->>'trade_id')::uuid;

  v_res := public.friend_trade_create(v_s2, 0, 0, array[v_p1], array[]::uuid[], 'Double offer');
  assert (v_res->>'ok')::boolean = false, 'Reserved item must not be double-offered';

  perform pg_temp.ft_login(v_s2);
  v_res := public.friend_trade_respond(v_trade_id, 'accept');
  assert (v_res->>'ok')::boolean = true, 'Swap accept must succeed';

  select user_id into v_owner from public.user_xp_purchases where id = v_p1;
  assert v_owner = v_s2, 'item1 should transfer to s2';
  select user_id into v_owner from public.user_xp_purchases where id = v_p2;
  assert v_owner = v_s1, 'item2 should transfer to s1';

  select active_frame into v_frame from public.profiles where id = v_s1;
  assert v_frame is null, 'Traded frame must be unequipped from previous owner';
  assert not exists (
    select 1 from public.profiles where id = v_s1 and active_cosmetics->>'frame' = v_item1
  ), 'Traded frame must be removed from active_cosmetics';

  assert (select points from public.profiles where id = v_s1) = v_bal1 - 25,
    format('Expected s1=%s after swap', v_bal1 - 25);
  assert (select points from public.profiles where id = v_s2) = v_bal2 + 25,
    format('Expected s2=%s after swap', v_bal2 + 25);

  -- 6. Admin analytics spend totals unchanged by transferring purchase owner.
  perform pg_temp.ft_login(v_admin);
  v_analytics_after := public.admin_xp_shop_analytics();
  assert v_analytics_after->>'xp_spent' = v_analytics_before->>'xp_spent',
    'admin_xp_shop_analytics xp_spent must not change on item trade';

  -- 7. Duplicate item ownership rejected.
  perform pg_temp.ft_login(v_s1);
  insert into public.user_xp_purchases (user_id, item_key, cost_xp)
  values (v_s1, v_item1, 150) returning id into v_p1;
  v_res := public.friend_trade_create(v_s2, 0, 0, array[v_p1], array[]::uuid[], 'Dup');
  assert (v_res->>'ok')::boolean = false, 'Cannot offer item recipient already owns';

  -- 8. Decline & cancel leave balances untouched.
  v_res := public.friend_trade_create(v_s2, 10, 0, array[]::uuid[], array[]::uuid[], 'Cancel me');
  v_trade_id := (v_res->>'trade_id')::uuid;
  v_res := public.friend_trade_respond(v_trade_id, 'cancel');
  assert (v_res->>'ok')::boolean = true and v_res->>'status' = 'cancelled', 'Cancel must succeed';

  v_res := public.friend_trade_create(v_s2, 10, 0, array[]::uuid[], array[]::uuid[], 'Decline me');
  v_trade_id := (v_res->>'trade_id')::uuid;
  perform pg_temp.ft_login(v_s2);
  v_res := public.friend_trade_respond(v_trade_id, 'decline');
  assert (v_res->>'ok')::boolean = true and v_res->>'status' = 'declined', 'Decline must succeed';

  -- 9. Lazy expiry marks overdue pending offers expired.
  perform pg_temp.ft_login(v_s1);
  v_res := public.friend_trade_create(v_s2, 10, 0, array[]::uuid[], array[]::uuid[], 'Expire me');
  v_trade_id2 := (v_res->>'trade_id')::uuid;
  update public.friend_trades set expires_at = now() - interval '1 minute' where id = v_trade_id2;
  perform public.friend_trade_list('all', 20);
  assert (select status from public.friend_trades where id = v_trade_id2) = 'expired',
    'Overdue trade must lazily expire';

  -- 10. Daily accepted trade limit (5 total; already completed 2 above).
  for v_i in 3..5 loop
    perform pg_temp.ft_login(v_s1);
    v_res := public.friend_trade_create(v_s2, 1, 0, array[]::uuid[], array[]::uuid[], 'Daily ' || v_i);
    assert (v_res->>'ok')::boolean = true, 'Trade within daily limit must succeed';
    perform pg_temp.ft_login(v_s2);
    v_res := public.friend_trade_respond((v_res->>'trade_id')::uuid, 'accept');
    assert (v_res->>'ok')::boolean = true, 'Accept within daily limit must succeed';
  end loop;

  perform pg_temp.ft_login(v_s1);
  v_res := public.friend_trade_create(v_s2, 1, 0, array[]::uuid[], array[]::uuid[], 'Over limit');
  assert (v_res->>'ok')::boolean = false, '6th trade in same day must be blocked';

  raise notice 'All friend trading assertions passed.';
end;
$$;

rollback;
