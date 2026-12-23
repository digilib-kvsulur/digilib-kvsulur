-- Enhanced password reset: OTP codes, hourly delivery limits, and Google-link awareness.
-- Edge Functions access OTP and delivery-limit tables with the service role only.

CREATE TABLE IF NOT EXISTS public.password_reset_otps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  code_hash text NOT NULL,
  salt text NOT NULL,
  expires_at timestamptz NOT NULL,
  attempts integer NOT NULL DEFAULT 0,
  max_attempts integer NOT NULL DEFAULT 5,
  consumed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_password_reset_otps_user_active
  ON public.password_reset_otps (user_id, created_at DESC)
  WHERE consumed_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_password_reset_otps_expires_at
  ON public.password_reset_otps (expires_at);

ALTER TABLE public.password_reset_otps ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.password_reset_otps FROM anon, authenticated;
GRANT ALL ON TABLE public.password_reset_otps TO service_role;

-- Extend delivery limits to support both per-minute cooldown and hourly cap.
ALTER TABLE public.password_reset_delivery_limits
  ADD COLUMN IF NOT EXISTS window_started_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS request_count integer NOT NULL DEFAULT 1;

-- Upgrade recovery lookup to also search by google_email and report Google link status.
DROP FUNCTION IF EXISTS public.get_account_recovery_options(text);

CREATE OR REPLACE FUNCTION public.get_account_recovery_options(identifier text)
RETURNS TABLE(
  user_id uuid,
  auth_email text,
  first_name text,
  last_name text,
  role text,
  student_class text,
  admission_number text,
  has_personal_email boolean,
  masked_email text,
  is_dummy_email boolean,
  has_google_linked boolean,
  masked_google_email text
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_rec record;
  v_target_email text;
  v_is_dummy boolean;
  v_masked text;
  v_has_google boolean := false;
  v_masked_google text := NULL;
  v_google_raw text;
BEGIN
  IF identifier IS NULL OR trim(identifier) = '' THEN RETURN; END IF;

  SELECT p.id,
         u.email AS auth_email,
         p.email AS profile_email,
         p.notification_email,
         p.google_email,
         p.first_name,
         p.last_name,
         p.role,
         p.student_class,
         p.admission_number
  INTO v_rec
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE lower(trim(p.email)) = lower(trim(identifier))
     OR lower(trim(p.notification_email)) = lower(trim(identifier))
     OR lower(trim(p.google_email)) = lower(trim(identifier))
     OR lower(trim(u.email)) = lower(trim(identifier))
     OR lower(trim(p.username)) = lower(trim(identifier))
     OR trim(p.phone) = trim(identifier)
     OR trim(p.admission_number) = trim(identifier)
  LIMIT 1;

  IF NOT FOUND THEN RETURN; END IF;

  v_is_dummy := coalesce(v_rec.auth_email, '') ~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$';

  -- Detect whether a Google identity or google_email is linked to this account.
  v_google_raw := NULLIF(lower(trim(coalesce(v_rec.google_email, ''))), '');
  IF v_google_raw IS NOT NULL THEN
    v_has_google := true;
    v_masked_google := left(split_part(v_google_raw, '@', 1), 1) || '***@' || split_part(v_google_raw, '@', 2);
  ELSE
    SELECT EXISTS (
      SELECT 1 FROM auth.identities i
      WHERE i.user_id = v_rec.id AND i.provider = 'google'
    ) INTO v_has_google;
  END IF;

  -- Gmail is preferred, then any other non-placeholder address.
  SELECT candidate INTO v_target_email
  FROM unnest(ARRAY[v_rec.google_email, v_rec.notification_email, v_rec.profile_email, v_rec.auth_email]) AS candidate
  WHERE candidate ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
    AND candidate !~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$'
  ORDER BY CASE WHEN candidate ~* '@gmail\.com$' THEN 0 ELSE 1 END
  LIMIT 1;

  IF v_target_email IS NOT NULL THEN
    v_masked := left(split_part(v_target_email, '@', 1), 1) || '***@' || split_part(v_target_email, '@', 2);
  END IF;

  RETURN QUERY SELECT
    v_rec.id,
    v_rec.auth_email,
    v_rec.first_name,
    v_rec.last_name,
    v_rec.role,
    v_rec.student_class,
    v_rec.admission_number,
    (v_target_email IS NOT NULL),
    v_masked,
    v_is_dummy,
    v_has_google,
    v_masked_google;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_account_recovery_options(text) TO anon, authenticated;
