-- Class 11 subject combinations are optional and tenant-local.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS subject_stream TEXT;
