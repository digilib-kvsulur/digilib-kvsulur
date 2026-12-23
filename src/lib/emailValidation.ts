const EXACT_ALLOWED_EMAILS = new Set(["dlms@kvsulur.in"]);

export function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}

export function isGmailEmail(email: string): boolean {
  const normalized = normalizeEmail(email);
  return /^[^\s@]+@gmail\.com$/.test(normalized);
}

export function isAllowedEmail(email: string): boolean {
  const normalized = normalizeEmail(email);
  if (!normalized) return false;
  if (EXACT_ALLOWED_EMAILS.has(normalized)) return true;
  return isGmailEmail(normalized);
}

/**
 * Returns true when a user's stored profile email must be migrated to Gmail
 * (or the official dlms@kvsulur.in account) on login.
 */
export function needsGmailEmailUpdate(
  profile?: {
    email?: string | null;
    notification_email?: string | null;
    google_email?: string | null;
    notification_email_confirmed_at?: string | null;
  } | null,
  fallbackAuthEmail?: string | null
): boolean {
  if (!profile) return false;
  const candidate =
    profile.notification_email ||
    profile.google_email ||
    profile.email ||
    fallbackAuthEmail ||
    "";
  if (!isAllowedEmail(candidate)) return true;
  return false;
}

export const ALLOWED_EMAIL_HINT =
  "Please use a valid Gmail address (@gmail.com). School/other domains (including @kvsulur.com) are not accepted.";
