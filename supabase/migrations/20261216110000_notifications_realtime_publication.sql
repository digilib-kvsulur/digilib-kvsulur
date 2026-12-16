-- Realtime delivery for the notification bell.
--
-- The bell subscribes to postgres_changes on public.notifications. In some
-- tenant projects the table is missing from the supabase_realtime publication
-- (the original ADD TABLE ran before this project existed), which silently
-- disables live updates even though everything else works. This is idempotent
-- so it can be re-applied safely.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime'
  ) AND NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
END $$;
