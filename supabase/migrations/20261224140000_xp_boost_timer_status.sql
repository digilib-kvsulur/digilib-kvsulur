-- Small authenticated status endpoint for the persistent XP boost countdown.
CREATE OR REPLACE FUNCTION public.active_xp_boost_until()
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT MAX(expires_at)
  FROM public.user_xp_boosts
  WHERE user_id = auth.uid()
    AND starts_at <= now()
    AND expires_at > now();
$$;
REVOKE ALL ON FUNCTION public.active_xp_boost_until() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.active_xp_boost_until() TO authenticated;
