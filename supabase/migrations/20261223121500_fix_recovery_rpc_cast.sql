-- Fix Postgres 42804 return type mismatch: auth.users.email is varchar(255),
-- so explicitly cast every returned column to match the function signature.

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
         u.email::text AS auth_email,
         p.email::text AS profile_email,
         p.notification_email::text AS notification_email,
         p.google_email::text AS google_email,
         p.first_name::text AS first_name,
         p.last_name::text AS last_name,
         p.role::text AS role,
         p.student_class::text AS student_class,
         p.admission_number::text AS admission_number
  INTO v_rec
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE lower(trim(coalesce(p.email, ''))) = lower(trim(identifier))
     OR lower(trim(coalesce(p.notification_email, ''))) = lower(trim(identifier))
     OR lower(trim(coalesce(p.google_email, ''))) = lower(trim(identifier))
     OR lower(trim(coalesce(u.email::text, ''))) = lower(trim(identifier))
     OR lower(trim(coalesce(p.username, ''))) = lower(trim(identifier))
     OR trim(coalesce(p.phone, '')) = trim(identifier)
     OR trim(coalesce(p.admission_number, '')) = trim(identifier)
  LIMIT 1;

  IF NOT FOUND THEN RETURN; END IF;

  v_is_dummy := coalesce(v_rec.auth_email, '') ~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$';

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
    v_rec.id::uuid,
    v_rec.auth_email::text,
    v_rec.first_name::text,
    v_rec.last_name::text,
    v_rec.role::text,
    v_rec.student_class::text,
    v_rec.admission_number::text,
    (v_target_email IS NOT NULL)::boolean,
    v_masked::text,
    v_is_dummy::boolean,
    v_has_google::boolean,
    v_masked_google::text;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_account_recovery_options(text) TO anon, authenticated;
