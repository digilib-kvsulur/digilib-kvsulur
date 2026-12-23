import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.4";
import { sendMailWithFailover } from "../_shared/mailer.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const PLACEHOLDER_EMAIL_RE = /@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$/i;
const isPlaceholderEmail = (email = "") => PLACEHOLDER_EMAIL_RE.test(email.trim());
const isEmail = (email = "") => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
const isGmail = (email = "") => /@gmail\.com$/i.test(email.trim());

const allowedTurnstileHostnames = new Set([
  "dlms.kvsulur.in",
  "dlmskvsulur.vercel.app",
  ...(Deno.env.get("TURNSTILE_ALLOWED_HOSTNAMES") || "")
    .split(",")
    .map((host) => host.trim().toLowerCase())
    .filter(Boolean),
]);

const allowedRedirectOrigins = new Set([
  "https://dlms.kvsulur.in",
  "https://dlmskvsulur.vercel.app",
  "http://localhost:5173",
  "http://localhost:3000",
  "http://localhost:8080",
  "http://127.0.0.1:5173",
  ...(Deno.env.get("ALLOWED_REDIRECT_ORIGINS") || "")
    .split(",")
    .map((origin) => origin.trim().replace(/\/+$/, ""))
    .filter(Boolean),
]);

const preferredRecipient = (...candidates: Array<string | null | undefined>) => {
  const emails = candidates
    .map((email) => (email || "").trim().toLowerCase())
    .filter((email) => isEmail(email) && !isPlaceholderEmail(email));
  return emails.find(isGmail) || emails[0] || "";
};

function resolveResetRedirectUrl(requestedRedirect?: unknown): string {
  const fallback =
    Deno.env.get("PASSWORD_RESET_REDIRECT_URL")?.trim() ||
    "https://dlms.kvsulur.in/reset-password";
  if (typeof requestedRedirect !== "string" || !requestedRedirect.trim()) {
    return fallback;
  }
  try {
    const parsed = new URL(requestedRedirect.trim());
    if (allowedRedirectOrigins.has(parsed.origin)) {
      return `${parsed.origin}/reset-password`;
    }
  } catch {
    // Ignore invalid URL and use canonical fallback
  }
  return fallback;
}

const escapeHtml = (value: string) =>
  value.replace(/[&<>"']/g, (ch) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#039;" }[ch] || ch)
  );

function generateOtpCode(): string {
  const bytes = new Uint32Array(1);
  crypto.getRandomValues(bytes);
  return String(bytes[0] % 1_000_000).padStart(6, "0");
}

function generateSalt(): string {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

async function hashOtp(salt: string, code: string): Promise<string> {
  const data = new TextEncoder().encode(`${salt}:${code}`);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

function buildResetEmailHtml(params: {
  name: string;
  otpCode: string;
  link: string;
  otpExpiryMinutes: number;
  mode: "both" | "otp" | "link";
}): string {
  const { name, otpCode, link, otpExpiryMinutes, mode } = params;
  const formattedOtp = `${otpCode.slice(0, 3)} ${otpCode.slice(3)}`;
  const showOtp = mode === "both" || mode === "otp";
  const showLink = mode === "both" || mode === "link";

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Reset your KV Sulur DLMS password</title>
</head>
<body style="margin:0;padding:0;background:#f1f5f9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#1e293b;">
  <table width="100%" border="0" cellpadding="0" cellspacing="0" style="background:#f1f5f9;padding:28px 12px;">
    <tr><td align="center">
      <table width="100%" border="0" cellpadding="0" cellspacing="0" style="max-width:560px;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid #e2e8f0;box-shadow:0 8px 24px -8px rgba(15,23,42,0.12);">
        <tr>
          <td style="background:linear-gradient(135deg,#1e3a8a 0%,#4f46e5 100%);padding:24px 28px;text-align:center;">
            <img src="https://dlms.kvsulur.in/apple-touch-icon.png" alt="Team DLMS" width="56" height="56" style="display:inline-block;border-radius:14px;border:2px solid rgba(255,255,255,0.25);" />
            <h1 style="margin:10px 0 2px;font-size:18px;font-weight:800;color:#ffffff;letter-spacing:-0.01em;">KV Sulur Digital Library</h1>
            <p style="margin:0;font-size:12px;color:rgba(255,255,255,0.82);font-weight:600;letter-spacing:0.06em;text-transform:uppercase;">Password Reset Security</p>
          </td>
        </tr>
        <tr>
          <td style="padding:28px;">
            <p style="margin:0 0 12px;font-size:15px;">Dear <strong>${escapeHtml(name)}</strong>,</p>
            <p style="margin:0 0 20px;font-size:14px;line-height:1.6;color:#475569;">
              We received a request to reset your KV Sulur Digital Library password.${
                showOtp && showLink
                  ? " Use either the 6-digit verification code or the reset button below."
                  : showOtp
                  ? " Enter the 6-digit verification code below on the password reset screen."
                  : " Click the button below to choose a new password."
              }
            </p>

            ${showOtp ? `
            <div style="background:#eef2ff;border:1.5px solid #c7d2fe;border-radius:14px;padding:18px;text-align:center;margin:0 0 22px;">
              <p style="margin:0 0 6px;font-size:11px;font-weight:700;letter-spacing:0.1em;text-transform:uppercase;color:#4338ca;">One-Time Verification Code (OTP)</p>
              <p style="margin:0;font-family:'SFMono-Regular',Consolas,'Liberation Mono',Menlo,monospace;font-size:32px;font-weight:900;letter-spacing:0.22em;color:#1e1b4b;">${formattedOtp}</p>
              <p style="margin:8px 0 0;font-size:11px;color:#6366f1;font-weight:600;">Expires in ${otpExpiryMinutes} minutes • Single use only</p>
            </div>
            ` : ""}

            ${showLink ? `
            <div style="text-align:center;margin:0 0 18px;">
              <a href="${link}" ses:no-track style="display:inline-block;background:#4f46e5;color:#ffffff;text-decoration:none;padding:13px 26px;border-radius:10px;font-size:14px;font-weight:700;box-shadow:0 4px 12px rgba(79,70,229,0.28);">Reset My Password</a>
            </div>
            <p style="margin:0 0 20px;font-size:12px;color:#64748b;line-height:1.5;word-break:break-all;background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:12px;">
              If the button doesn't open, copy and paste this link into your browser:<br/>
              <a href="${link}" ses:no-track style="color:#4f46e5;text-decoration:underline;">${escapeHtml(link)}</a>
            </p>
            ` : ""}

            <div style="border-top:1px solid #e2e8f0;padding-top:16px;margin-top:8px;">
              <p style="margin:0;font-size:12px;color:#64748b;line-height:1.5;">
                <strong style="color:#334155;">Security tip:</strong> Never share this code or link with anyone. If you did not request a password reset, you can safely ignore this email — your password will remain unchanged.
              </p>
              <p style="margin:12px 0 0;font-size:12px;color:#94a3b8;">— PM SHRI KV AFS Sulur Digital Library Team</p>
            </div>
          </td>
        </tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`;
}

function buildResetEmailText(params: {
  name: string;
  otpCode: string;
  link: string;
  otpExpiryMinutes: number;
  mode: "both" | "otp" | "link";
}): string {
  const { name, otpCode, link, otpExpiryMinutes, mode } = params;
  const lines = [
    `Dear ${name},`,
    "",
    "We received a request to reset your KV Sulur Digital Library password.",
    "",
  ];
  if (mode === "both" || mode === "otp") {
    lines.push(`Your 6-digit OTP code: ${otpCode}`);
    lines.push(`(Expires in ${otpExpiryMinutes} minutes, single use only.)`);
    lines.push("");
  }
  if (mode === "both" || mode === "link") {
    lines.push(`Reset link: ${link}`);
    lines.push("");
  }
  lines.push("If you did not request this, you can safely ignore this email.");
  lines.push("— Team DLMS");
  return lines.join("\n");
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const COOLDOWN_MS = 60_000;
const HOURLY_WINDOW_MS = 60 * 60_000;
const MAX_REQUESTS_PER_HOUR = 5;
const OTP_EXPIRY_MINUTES = 10;

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: corsHeaders });

  // Uniform public response so unauthenticated requests do not leak account existence.
  const accepted = () =>
    json({
      ok: true,
      cooldownSeconds: 60,
      otpExpiresInSeconds: OTP_EXPIRY_MINUTES * 60,
      hasOtp: true,
    });

  try {
    const body = await request.json().catch(() => ({}));
    const { identifier, captchaToken, redirectTo, mode: rawMode } = body as {
      identifier?: string;
      captchaToken?: string;
      redirectTo?: string;
      mode?: string;
    };
    const mode: "both" | "otp" | "link" =
      rawMode === "otp" || rawMode === "link" ? rawMode : "both";

    const url = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(url, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const authHeader = request.headers.get("Authorization") || "";
    let authenticatedUser: { id: string } | null = null;
    if (authHeader && !authHeader.endsWith(Deno.env.get("SUPABASE_ANON_KEY") || "__none__")) {
      const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: authHeader } },
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { data } = await userClient.auth.getUser();
      authenticatedUser = data.user ? { id: data.user.id } : null;
    }

    if (!authenticatedUser) {
      const turnstileSecret = Deno.env.get("TURNSTILE_SECRET_KEY")?.trim();
      if (turnstileSecret) {
        if (typeof captchaToken !== "string" || !captchaToken) {
          return json({ error: "Complete the verification challenge and try again." }, 400);
        }

        const verificationBody = new URLSearchParams({ secret: turnstileSecret, response: captchaToken });
        const verificationResponse = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
          method: "POST",
          headers: { "Content-Type": "application/x-www-form-urlencoded" },
          body: verificationBody,
        });
        const verification = await verificationResponse.json();
        if (
          !verificationResponse.ok ||
          !verification.success ||
          typeof verification.hostname !== "string" ||
          !allowedTurnstileHostnames.has(verification.hostname.toLowerCase())
        ) {
          return json({ error: "Verification expired or failed. Please try again." }, 400);
        }
      } else {
        console.warn("[send-password-reset] TURNSTILE_SECRET_KEY not set — relying on rate limits & OTP security");
      }
    }

    const lookup = String(identifier || "").trim();
    if (!authenticatedUser && (!lookup || lookup.length > 255)) return accepted();

    const selectCols = "id, first_name, last_name, email, notification_email, google_email";
    let profile: any = null;
    if (authenticatedUser) {
      const { data, error } = await admin
        .from("profiles")
        .select(selectCols)
        .eq("id", authenticatedUser.id)
        .maybeSingle();
      if (error) throw error;
      profile = data;
      if (!profile) return json({ error: "Could not find your account profile." }, 404);
    } else {
      const [byEmail, byNotif, byGoogle, byUsername, byAdmission] = await Promise.all([
        admin.from("profiles").select(selectCols).ilike("email", lookup).maybeSingle(),
        admin.from("profiles").select(selectCols).ilike("notification_email", lookup).maybeSingle(),
        admin.from("profiles").select(selectCols).ilike("google_email", lookup).maybeSingle(),
        admin.from("profiles").select(selectCols).ilike("username", lookup).maybeSingle(),
        admin.from("profiles").select(selectCols).eq("admission_number", lookup).maybeSingle(),
      ]);
      profile = byEmail.data || byGoogle.data || byNotif.data || byUsername.data || byAdmission.data;
      if (!profile) return accepted();
    }

    const { data: authUserData, error: authUserError } = await admin.auth.admin.getUserById(profile.id);
    if (authUserError) throw authUserError;

    const recipient = preferredRecipient(
      profile.google_email,
      profile.notification_email,
      profile.email,
      authUserData.user?.email
    );
    if (!recipient) {
      if (authenticatedUser) {
        return json({ error: "No verified recovery email is configured for this account." }, 400);
      }
      return accepted();
    }

    // Rate limiting: 60s cooldown + 5 requests/hour window
    const nowMs = Date.now();
    const { data: limitRow } = await admin
      .from("password_reset_delivery_limits")
      .select("last_requested_at, window_started_at, request_count")
      .eq("user_id", profile.id)
      .maybeSingle();

    let nextWindowStart = new Date(nowMs).toISOString();
    let nextCount = 1;

    if (limitRow) {
      const elapsedSinceLast = nowMs - new Date(limitRow.last_requested_at).getTime();
      if (elapsedSinceLast < COOLDOWN_MS) {
        const waitSeconds = Math.ceil((COOLDOWN_MS - elapsedSinceLast) / 1000);
        if (authenticatedUser) {
          return json({ error: `Please wait ${waitSeconds}s before requesting another password reset email.` }, 429);
        }
        return accepted();
      }

      const windowStartMs = limitRow.window_started_at
        ? new Date(limitRow.window_started_at).getTime()
        : 0;
      if (nowMs - windowStartMs < HOURLY_WINDOW_MS) {
        if ((limitRow.request_count || 0) >= MAX_REQUESTS_PER_HOUR) {
          if (authenticatedUser) {
            return json({ error: "Hourly password reset limit reached. Please wait or contact the librarian." }, 429);
          }
          return accepted();
        }
        nextWindowStart = limitRow.window_started_at;
        nextCount = (limitRow.request_count || 0) + 1;
      }
    }

    if (!authUserData.user?.email) {
      if (authenticatedUser) {
        return json({ error: "This account has no login email. Contact the librarian for help." }, 400);
      }
      return accepted();
    }

    const targetRedirect = resolveResetRedirectUrl(redirectTo);
    const { data: linkData, error: linkError } = await admin.auth.admin.generateLink({
      type: "recovery",
      email: authUserData.user.email,
      options: { redirectTo: targetRedirect },
    });
    if (linkError || !linkData.properties?.action_link) {
      throw linkError || new Error("Could not create recovery link");
    }

    // Prefer a direct app link using token_hash so email link scanners and
    // Supabase redirect allow-list mismatches cannot break recovery.
    let finalResetLink = linkData.properties.action_link;
    if (linkData.properties.hashed_token) {
      const directUrl = new URL(targetRedirect);
      directUrl.searchParams.set("token_hash", linkData.properties.hashed_token);
      directUrl.searchParams.set("type", "recovery");
      finalResetLink = directUrl.toString();
    }

    // Create and persist salted SHA-256 hash of a fresh 6-digit OTP
    const otpCode = generateOtpCode();
    const salt = generateSalt();
    const codeHash = await hashOtp(salt, otpCode);
    const expiresAt = new Date(nowMs + OTP_EXPIRY_MINUTES * 60_000).toISOString();

    // Invalidate any previous unused OTPs for this user
    await admin
      .from("password_reset_otps")
      .update({ consumed_at: new Date(nowMs).toISOString() })
      .eq("user_id", profile.id)
      .is("consumed_at", null);

    const { error: otpInsertErr } = await admin.from("password_reset_otps").insert({
      user_id: profile.id,
      code_hash: codeHash,
      salt,
      expires_at: expiresAt,
      attempts: 0,
      max_attempts: 5,
    });
    if (otpInsertErr) {
      console.error("Failed to store password reset OTP:", otpInsertErr);
      // If OTP table migration hasn't been applied yet, still deliver the reset link gracefully.
    }

    const displayName = `${profile.first_name || "Library"} ${profile.last_name || "Member"}`.trim();
    const effectiveMode: "both" | "otp" | "link" = otpInsertErr ? "link" : mode;
    const subject =
      effectiveMode === "otp"
        ? `Your KV Sulur Library reset code: ${otpCode}`
        : `Reset your KV Sulur Library password (Code: ${otpCode})`;

    const mailResult = await sendMailWithFailover({
      to: recipient,
      subject: effectiveMode === "link" ? "Reset your KV Sulur Library password" : subject,
      html: buildResetEmailHtml({
        name: displayName,
        otpCode,
        link: finalResetLink,
        otpExpiryMinutes: OTP_EXPIRY_MINUTES,
        mode: effectiveMode,
      }),
      text: buildResetEmailText({
        name: displayName,
        otpCode,
        link: finalResetLink,
        otpExpiryMinutes: OTP_EXPIRY_MINUTES,
        mode: effectiveMode,
      }),
      tags: ["password-reset"],
    });

    console.info(`[send-password-reset] delivered via ${mailResult.provider} (fallback=${mailResult.fallbackUsed})`);

    await admin.from("password_reset_delivery_limits").upsert({
      user_id: profile.id,
      last_requested_at: new Date(nowMs).toISOString(),
      window_started_at: nextWindowStart,
      request_count: nextCount,
    });
  } catch (error) {
    console.error("Password reset delivery failed", error);
    return json(
      { error: "The reset email could not be delivered. Please try again later or contact the librarian." },
      502
    );
  }

  return accepted();
});
