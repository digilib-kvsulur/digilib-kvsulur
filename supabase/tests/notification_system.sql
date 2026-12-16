-- Notification system invariants.
-- Run as a database owner (SQL editor or psql). Everything happens inside a
-- transaction that ROLLBACKs, so no rows are left behind.
--
-- Covers:
--   * per-user read state for broadcasts (no shared is_read flag)
--   * member/staff INSERT policies
--   * unread counts and the feed RPC
--   * duplicate suppression and notify_admins targeting

begin;

create extension if not exists pgcrypto;

create or replace function pg_temp.notify_login(p_uid uuid)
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

create or replace function pg_temp.notify_make_user(p_role text)
returns uuid
language plpgsql
as $$
declare
  v_id uuid := gen_random_uuid();
  v_email text := 'notif-' || v_id || '@example.test';
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
  ) values (
    '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
    v_email, crypt('notif-test', gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(),
    '', '', '', ''
  );
  insert into public.profiles (id, first_name, last_name, email, role, is_approved, points)
  values (v_id, initcap(p_role), 'NotifTester', v_email, p_role, true, 0)
  on conflict (id) do update set role = excluded.role;
  return v_id;
end;
$$;

do $$
declare
  v_admin uuid;
  v_s1 uuid;
  v_s2 uuid;
  v_broadcast uuid;
  v_reporter uuid;
  v_base1 bigint;
  v_base2 bigint;
  v_unread bigint;
  v_feed_is_read boolean;
  v_count int;
  v_dup_before int;
  v_dup_after int;
begin
  v_admin := pg_temp.notify_make_user('admin');
  v_s1 := pg_temp.notify_make_user('student');
  v_s2 := pg_temp.notify_make_user('student');

  -- Baselines absorb any welcome notification created by profile triggers.
  perform pg_temp.notify_login(v_s1);
  v_base1 := public.notification_unread_count();
  perform pg_temp.notify_login(v_s2);
  v_base2 := public.notification_unread_count();

  -- ---------------------------------------------------------------- member writes
  perform pg_temp.notify_login(v_s1);
  set local role authenticated;

  -- Students may notify themselves...
  insert into public.notifications (title, message, target_user_id, sent_by)
  values ('Self note', 'member self insert', v_s1, v_s1);

  -- ...and peers, but never broadcast to the whole school. The row may be
  -- rejected by RLS or silently skipped by the member guard trigger.
  insert into public.notifications (title, message, target_user_id, sent_by)
  values ('Peer note', 'member targeted insert', v_s2, v_s1);

  begin
    insert into public.notifications (title, message, target_user_id, sent_by)
    values ('Broadcast attempt', 'should be denied', null, v_s1);
  exception when insufficient_privilege then
    null;
  end;

  reset role;

  select count(*) into v_count
  from public.notifications
  where title = 'Broadcast attempt';
  if v_count <> 0 then
    raise exception 'student broadcast insert should not persist';
  end if;

  -- --------------------------------------------------------------- admin broadcast
  perform pg_temp.notify_login(v_admin);
  set local role authenticated;
  insert into public.notifications (title, message, target_user_id, sent_by)
  values ('School announcement', 'broadcast to everyone', null, v_admin)
  returning id into v_broadcast;
  reset role;

  -- ------------------------------------------------------------- unread per user
  perform pg_temp.notify_login(v_s1);
  v_unread := public.notification_unread_count();
  if v_unread <> v_base1 + 2 then
    raise exception 'student1 should have 2 new unread (self + broadcast), got % (base %)',
      v_unread - v_base1, v_base1;
  end if;

  perform pg_temp.notify_login(v_s2);
  v_unread := public.notification_unread_count();
  if v_unread <> v_base2 + 2 then
    raise exception 'student2 should have 2 new unread (peer + broadcast), got % (base %)',
      v_unread - v_base2, v_base2;
  end if;

  -- student1 reads everything; student2 must keep their own unread state
  perform pg_temp.notify_login(v_s1);
  perform public.notification_mark_all_read();
  if public.notification_unread_count() <> 0 then
    raise exception 'student1 should have no unread notifications after mark_all_read';
  end if;

  select count(*) into v_count
  from public.notification_feed(100, null, null, true)
  where id = v_broadcast;
  if v_count <> 0 then
    raise exception 'broadcast still returned by unread feed for student1';
  end if;

  perform pg_temp.notify_login(v_s2);
  if public.notification_unread_count() <> v_base2 + 2 then
    raise exception 'student2 unread changed after another user read the broadcast';
  end if;

  select is_read into v_feed_is_read
  from public.notification_feed(100, null, null, false)
  where id = v_broadcast;
  if v_feed_is_read is distinct from false then
    raise exception 'broadcast should be unread for student2';
  end if;

  -- ------------------------------------------------------------ duplicate guard
  perform pg_temp.notify_login(v_s1);
  select count(*) into v_dup_before
  from public.notifications
  where target_user_id = v_s2 and sent_by = v_s1 and title = 'Duplicate probe';

  set local role authenticated;
  insert into public.notifications (title, message, target_user_id, sent_by)
  values ('Duplicate probe', 'same body', v_s2, v_s1);
  insert into public.notifications (title, message, target_user_id, sent_by)
  values ('Duplicate probe', 'same body', v_s2, v_s1);
  reset role;

  select count(*) into v_dup_after
  from public.notifications
  where target_user_id = v_s2 and sent_by = v_s1 and title = 'Duplicate probe';

  if v_dup_after - v_dup_before <> 1 then
    raise exception 'duplicate notification guard failed (added %)', v_dup_after - v_dup_before;
  end if;

  -- --------------------------------------------------------------- notify_admins
  v_reporter := pg_temp.notify_make_user('student');
  perform pg_temp.notify_login(v_reporter);
  v_count := public.notify_admins('Lost book', 'reported lost', 'warning');
  if v_count < 1 then
    raise exception 'notify_admins should reach at least the admin account';
  end if;

  select count(*) into v_count
  from public.notifications
  where target_user_id = v_s1 and title = 'Lost book';
  if v_count <> 0 then
    raise exception 'notify_admins leaked a notification to a student';
  end if;

  select count(*) into v_count
  from public.notifications
  where target_user_id = v_admin and title = 'Lost book' and type = 'warning';
  if v_count <> 1 then
    raise exception 'notify_admins did not create a targeted admin notification';
  end if;

  raise notice 'notification_system tests passed';
end;
$$;

rollback;
