export interface MailMessage {
  to: string;
  subject: string;
  html: string;
  text?: string;
  from?: string;
  replyTo?: string;
  tags?: string[];
}

export interface MailResult {
  provider: "resend" | "brevo";
  id?: string;
  fallbackUsed: boolean;
}

function parseSender(raw: string): { name: string; email: string } {
  const trimmed = raw.trim();
  const match = trimmed.match(/^"?([^"<]+)"?\s*<([^>]+)>$/);
  if (match) {
    return {
      name: match[1].trim(),
      email: match[2].trim(),
    };
  }
  return {
    name: "Team DLMS",
    email: trimmed,
  };
}

function stripHtml(html: string): string {
  return html
    .replace(/<style[\s\S]*?<\/style>/gi, "")
    .replace(/<script[\s\S]*?<\/script>/gi, "")
    .replace(/<br\s*\/?>/gi, "\n")
    .replace(/<\/(p|div|h1|h2|h3|h4|li|tr)>/gi, "\n")
    .replace(/<[^>]+>/g, "")
    .replace(/&nbsp;/gi, " ")
    .replace(/&amp;/gi, "&")
    .replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">")
    .replace(/&quot;/gi, '"')
    .replace(/&#039;/gi, "'")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

async function sendViaResend(msg: MailMessage): Promise<{ id?: string }> {
  const apiKey = Deno.env.get("RESEND_API_KEY")?.trim();
  if (!apiKey) throw new Error("RESEND_API_KEY is not configured");

  const from =
    msg.from ||
    Deno.env.get("RESEND_FROM_EMAIL")?.trim() ||
    Deno.env.get("LIBRARY_FROM_EMAIL")?.trim() ||
    "Team DLMS <dlms@kvsulur.in>";

  const payload: Record<string, unknown> = {
    from,
    to: [msg.to],
    subject: msg.subject,
    html: msg.html,
    text: msg.text || stripHtml(msg.html),
  };
  if (msg.replyTo) payload.reply_to = msg.replyTo;

  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    const reason = body?.message || body?.error || `HTTP ${response.status}`;
    throw new Error(`Resend failed: ${reason}`);
  }
  return { id: body?.id };
}

async function sendViaBrevo(msg: MailMessage): Promise<{ id?: string }> {
  const apiKey = Deno.env.get("BREVO_API_KEY")?.trim();
  if (!apiKey) throw new Error("BREVO_API_KEY is not configured");

  const rawFrom =
    msg.from ||
    Deno.env.get("BREVO_FROM_EMAIL")?.trim() ||
    Deno.env.get("LIBRARY_FROM_EMAIL")?.trim() ||
    "Team DLMS <dlms@kvsulur.in>";
  const sender = parseSender(rawFrom);

  const payload: Record<string, unknown> = {
    sender,
    to: [{ email: msg.to }],
    subject: msg.subject,
    htmlContent: msg.html,
    textContent: msg.text || stripHtml(msg.html),
  };
  if (msg.replyTo) payload.replyTo = { email: msg.replyTo };
  if (msg.tags?.length) payload.tags = msg.tags;

  const response = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: {
      "api-key": apiKey,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify(payload),
  });

  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    const reason = body?.message || body?.code || `HTTP ${response.status}`;
    throw new Error(`Brevo failed: ${reason}`);
  }
  return { id: body?.messageId };
}

/**
 * Send transactional email with automatic Resend <-> Brevo failover.
 * - `MAIL_PROVIDER` env can be `"resend"`, `"brevo"`, or `"auto"` (default: tries Resend first, falls back to Brevo).
 */
export async function sendMailWithFailover(msg: MailMessage): Promise<MailResult> {
  const hasResend = Boolean(Deno.env.get("RESEND_API_KEY")?.trim());
  const hasBrevo = Boolean(Deno.env.get("BREVO_API_KEY")?.trim());

  if (!hasResend && !hasBrevo) {
    throw new Error("No email provider configured (set RESEND_API_KEY and/or BREVO_API_KEY)");
  }

  const preferred = (Deno.env.get("MAIL_PROVIDER") || "auto").trim().toLowerCase();
  const providers: Array<"resend" | "brevo"> = [];

  if (preferred === "brevo") {
    if (hasBrevo) providers.push("brevo");
    if (hasResend) providers.push("resend");
  } else {
    if (hasResend) providers.push("resend");
    if (hasBrevo) providers.push("brevo");
  }

  const errors: string[] = [];
  for (let i = 0; i < providers.length; i++) {
    const provider = providers[i];
    try {
      const result = provider === "resend"
        ? await sendViaResend(msg)
        : await sendViaBrevo(msg);
      return {
        provider,
        id: result.id,
        fallbackUsed: i > 0,
      };
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      console.error(`[mailer] ${provider} delivery error:`, message);
      errors.push(message);
    }
  }

  throw new Error(`All configured email providers failed: ${errors.join(" | ")}`);
}

export function getConfiguredMailProviders(): Array<"resend" | "brevo"> {
  const list: Array<"resend" | "brevo"> = [];
  if (Deno.env.get("RESEND_API_KEY")?.trim()) list.push("resend");
  if (Deno.env.get("BREVO_API_KEY")?.trim()) list.push("brevo");
  return list;
}
