import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.4";
import { sendMailWithFailover } from "../_shared/mailer.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const isPlaceholderEmail = (email = "") =>
  /@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$/i.test(email.trim());
const isEmail = (email = "") => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
const isGmail = (email = "") => /@gmail\.com$/i.test(email.trim());
const preferredRecipient = (...candidates: Array<string | null | undefined>) => {
  const emails = candidates
    .map((email) => (email || "").trim().toLowerCase())
    .filter((email) => isEmail(email) && !isPlaceholderEmail(email));
  return emails.find(isGmail) || emails[0] || "";
};

const escapeHtml = (value: string) =>
  value.replace(/[&<>"']/g, (ch) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#039;" }[ch] || ch)
  );

async function hashOtp(salt: string, code: string): Promise<string> {
  const data = new TextEncoder().encode(`${salt}:${code}`);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function isPasswordStrong(password: string): string | null {
  if (password.length < 8) return "Password must be at least 8 characters long.";
  let met = 0;
  if (/[a-z]/.test(password)) met++;
  if (/[A-Z]/.test(password)) met++;
  if (/[0-9]/.test(password)) met++;
  if (/[^A-Za-z0-9]/.test(password)) met++;
  if (met < 2) {
    return "Password must include at least two of: lowercase, uppercase, number, or symbol.";
  }
  return null;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: corsHeaders });

  try {
    const body = await request.json().catch(() => ({}));
    const identifier = String(body.identifier || "").trim();
    const rawOtp = String(body.otp || "").replace(/\D/g, "");
    const newPassword = typeof body.newPassword === "string" ? body.newPassword : "";
    const verifyOnly = Boolean(body.verifyOnly);

    if (!identifier || identifier.length > 255) {
      return json({ error: "Account identifier is required." }, 400);
    }
    if (!/^\d{6}$/.test(rawOtp)) {
      return json({ error: "Please enter the 6-digit verification code from your email." }, 400);
    }
    if (!verifyOnly) {
      const strengthError = isPasswordStrong(newPassword);
      if (strengthError) return json({ error: strengthError }, 400);
    }

    const url = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(url, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const selectCols = "id, first_name, last_name, email, notification_email, google_email, admission_number";
    const [byEmail, byGoogle, byNotif, byUsername, byAdmission] = await Promise.all([
      admin.from("profiles").select(selectCols).ilike("email", identifier).maybeSingle(),
      admin.from("profiles").select(selectCols).ilike("google_email", identifier).maybeSingle(),
      admin.from("profiles").select(selectCols).ilike("notification_email", identifier).maybeSingle(),
      admin.from("profiles").select(selectCols).ilike("username", identifier).maybeSingle(),
      admin.from("profiles").select(selectCols).eq("admission_number", identifier).maybeSingle(),
    ]);
    const profile = byEmail.data || byGoogle.data || byNotif.data || byUsername.data || byAdmission.data;

    if (!profile) {
      return json({ error: "Invalid or expired verification code. Please request a new one." }, 400);
    }

    const { data: otpRow, error: otpErr } = await admin
      .from("password_reset_otps")
      .select("id, code_hash, salt, expires_at, attempts, max_attempts, consumed_at")
      .eq("user_id", profile.id)
      .is("consumed_at", null)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    if (otpErr) {
      console.error("OTP lookup failed:", otpErr);
      return json({ error: "Could not verify the code right now. Please try again." }, 500);
    }

    if (!otpRow) {
      return json({ error: "No active verification code found. Please request a new reset email." }, 400);
    }

    if (new Date(otpRow.expires_at).getTime() <= Date.now()) {
      await admin
        .from("password_reset_otps")
        .update({ consumed_at: new Date().toISOString() })
        .eq("id", otpRow.id);
      return json({ error: "This verification code has expired. Please request a new one." }, 400);
    }

    if (otpRow.attempts >= otpRow.max_attempts) {
      await admin
        .from("password_reset_otps")
        .update({ consumed_at: new Date().toISOString() })
        .eq("id", otpRow.id);
      return json({ error: "Too many incorrect attempts. Please request a new reset code." }, 429);
    }

    const expectedHash = await hashOtp(otpRow.salt, rawOtp);
    const matches = timingSafeEqualHex(expectedHash, otpRow.code_hash);

    if (!matches) {
      const nextAttempts = (otpRow.attempts || 0) + 1;
      const remaining = Math.max(0, (otpRow.max_attempts || 5) - nextAttempts);
      await admin
        .from("password_reset_otps")
        .update({
          attempts: nextAttempts,
          ...(remaining === 0 ? { consumed_at: new Date().toISOString() } : {}),
        })
        .eq("id", otpRow.id);
      return json(
        {
          error:
            remaining > 0
              ? `Incorrect verification code. ${remaining} attempt${remaining === 1 ? "" : "s"} remaining.`
              : "Too many incorrect attempts. Please request a new reset code.",
        },
        400
      );
    }

    if (verifyOnly) {
      return json({
        ok: true,
        verified: true,
        firstName: profile.first_name || "Member",
        admissionNumber: profile.admission_number || null,
      });
    }

    // Atomically consume the OTP so it cannot be replayed
    const { data: consumedRow, error: consumeErr } = await admin
      .from("password_reset_otps")
      .update({ consumed_at: new Date().toISOString() })
      .eq("id", otpRow.id)
      .is("consumed_at", null)
      .select("id")
      .maybeSingle();

    if (consumeErr || !consumedRow) {
      return json({ error: "This verification code has already been used. Please request a new one." }, 400);
    }

    const { error: updateErr } = await admin.auth.admin.updateUserById(profile.id, {
      password: newPassword,
    });
    if (updateErr) {
      console.error("Failed to update user password via OTP:", updateErr);
      return json({ error: updateErr.message || "Failed to update password. Please try again." }, 500);
    }

    // Best-effort security notification email
    const recipient = preferredRecipient(profile.google_email, profile.notification_email, profile.email);
    if (recipient) {
      const displayName = `${profile.first_name || "Library"} ${profile.last_name || "Member"}`.trim();
      sendMailWithFailover({
        to: recipient,
        subject: "Your KV Sulur Library password was changed",
        html: `<div style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Arial,sans-serif;max-width:540px;margin:auto;padding:24px;border:1px solid #e2e8f0;border-radius:16px;color:#1e293b;">
          <h2 style="margin:0 0 12px;font-size:18px;color:#1e3a8a;">Password Updated</h2>
          <p style="margin:0 0 12px;font-size:14px;">Dear <strong>${escapeHtml(displayName)}</strong>,</p>
          <p style="margin:0 0 12px;font-size:14px;line-height:1.6;">Your KV Sulur Digital Library password was just reset using a one-time verification code.</p>
          <p style="margin:0;font-size:12px;color:#64748b;">If you did not make this change, please contact the school librarian immediately.</p>
        </div>`,
        tags: ["password-changed"],
      }).catch((err) => console.warn("Password changed confirmation email skipped:", err));
    }

    return json({ ok: true, reset: true });
  } catch (error) {
    console.error("verify-password-reset-otp error:", error);
    return json({ error: "An unexpected error occurred while resetting your password." }, 500);
  }
});
