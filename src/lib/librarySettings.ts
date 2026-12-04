import { supabase } from "@/integrations/supabase/client";

export interface LibraryFineSettings {
  finePerDay: number;
  upiId: string;
  upiPayeeName: string;
}

export interface LibraryGoalSettings {
  monthlyReadingGoal: number;
}

const DEFAULT_FINE: LibraryFineSettings = {
  finePerDay: 1,
  upiId: "",
  upiPayeeName: "Digital Library & Learning Hub Library",
};

function parseJsonSetting(value: unknown): string {
  if (value == null) return "";
  if (typeof value === "string") return value;
  return String(value);
}

function parseNumberSetting(value: unknown, fallback: number): number {
  if (typeof value === "number" && !Number.isNaN(value)) return value;
  if (typeof value === "string") {
    const n = Number(value.replace(/^"|"$/g, ""));
    return Number.isNaN(n) ? fallback : n;
  }
  return fallback;
}

/** Days overdue: calendar-date comparison (avoids UTC midnight skew). */
export function getDaysOverdue(dueDate: string | Date): number {
  const dueStr =
    typeof dueDate === "string"
      ? dueDate.slice(0, 10)
      : `${dueDate.getFullYear()}-${String(dueDate.getMonth() + 1).padStart(2, "0")}-${String(dueDate.getDate()).padStart(2, "0")}`;
  const now = new Date();
  const todayStr = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
  const dueMs = Date.parse(`${dueStr}T00:00:00`);
  const todayMs = Date.parse(`${todayStr}T00:00:00`);
  if (Number.isNaN(dueMs) || Number.isNaN(todayMs)) return 0;
  return Math.max(0, Math.floor((todayMs - dueMs) / (1000 * 60 * 60 * 24)));
}

export function calculateFine(daysOverdue: number, finePerDay: number): number {
  if (daysOverdue <= 0 || finePerDay <= 0) return 0;
  return daysOverdue * finePerDay;
}

/** UPI deep link usable by GPay / PhonePe / Paytm / BHIM. */
export function buildUpiPaymentLink(opts: {
  upiId: string;
  payeeName: string;
  amount: number;
  note?: string;
}): string | null {
  const pa = opts.upiId.trim();
  if (!pa || opts.amount <= 0) return null;
  const params = new URLSearchParams({
    pa,
    pn: opts.payeeName || "Library",
    am: opts.amount.toFixed(2),
    cu: "INR",
    tn: opts.note || "Library overdue fine",
  });
  return `upi://pay?${params.toString()}`;
}

export async function fetchFineSettings(): Promise<LibraryFineSettings> {
  const { data } = await supabase
    .from("system_settings")
    .select("key, value")
    .in("key", ["fine_per_day", "upi_id", "upi_payee_name"]);

  const settings = { ...DEFAULT_FINE };
  (data || []).forEach((row: { key: string; value: unknown }) => {
    if (row.key === "fine_per_day") settings.finePerDay = parseNumberSetting(row.value, 1);
    if (row.key === "upi_id") settings.upiId = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "upi_payee_name") settings.upiPayeeName = parseJsonSetting(row.value).replace(/^"|"$/g, "") || DEFAULT_FINE.upiPayeeName;
  });
  return settings;
}

export async function fetchMonthlyReadingGoal(): Promise<number> {
  const { data } = await supabase
    .from("system_settings")
    .select("value")
    .eq("key", "monthly_reading_goal")
    .maybeSingle();
  return parseNumberSetting(data?.value, 3);
}

import { OFFICIAL_KV_TEMPLATE_URL, OFFICIAL_KV_LAYOUT } from "@/components/certificates/BuiltinTemplates";

export async function fetchCertificateTemplateUrl(): Promise<string | null> {
  const { data } = await supabase
    .from("system_settings")
    .select("value")
    .eq("key", "certificate_template_url")
    .maybeSingle();
  if (!data?.value || data.value === null) return OFFICIAL_KV_TEMPLATE_URL;
  const raw = parseJsonSetting(data.value).replace(/^"|"$/g, "");
  if (!raw || raw === "null") return OFFICIAL_KV_TEMPLATE_URL;
  return raw;
}

export async function saveCertificateTemplateUrl(url: string | null): Promise<void> {
  const { error } = await supabase.from("system_settings").upsert(
    [{ key: "certificate_template_url", value: url as any }],
    { onConflict: "key" }
  );
  if (error) throw error;
}

export type CertAlign = "left" | "center" | "right";

export interface CertFieldLayout {
  x: number;
  y: number;
  fontSize: number;
  visible: boolean;
  align: CertAlign;
  color?: string;
  bold?: boolean;
  fontFamily?: "serif" | "sans" | "display";
}

export interface CertificateLayout {
  // English Fields
  name: CertFieldLayout;
  className: CertFieldLayout;
  event: CertFieldLayout;
  during: CertFieldLayout;
  title: CertFieldLayout;
  description: CertFieldLayout;
  // Hindi Fields
  nameHindi: CertFieldLayout;
  classHindi: CertFieldLayout;
  eventHindi: CertFieldLayout;
  titleHindi: CertFieldLayout;
  // Shared / Common Fields
  commonText: CertFieldLayout;
  date: CertFieldLayout;
  certNumber: CertFieldLayout;
  schoolName: CertFieldLayout;
}

export const DEFAULT_CERTIFICATE_LAYOUT: CertificateLayout = OFFICIAL_KV_LAYOUT;

function parseFieldLayout(raw: unknown, fallback: CertFieldLayout): CertFieldLayout {
  if (!raw || typeof raw !== "object") return { ...fallback };
  const o = raw as Record<string, unknown>;
  const align = o.align === "left" || o.align === "right" || o.align === "center" ? o.align : fallback.align;
  return {
    x: typeof o.x === "number" ? o.x : fallback.x,
    y: typeof o.y === "number" ? o.y : fallback.y,
    fontSize: typeof o.fontSize === "number" ? o.fontSize : fallback.fontSize,
    visible: typeof o.visible === "boolean" ? o.visible : fallback.visible,
    align,
    color: typeof o.color === "string" ? o.color : fallback.color,
    bold: typeof o.bold === "boolean" ? o.bold : fallback.bold,
    fontFamily: o.fontFamily === "serif" || o.fontFamily === "sans" || o.fontFamily === "display" ? o.fontFamily : fallback.fontFamily,
  };
}

export async function fetchCertificateLayout(): Promise<CertificateLayout> {
  const { data } = await supabase
    .from("system_settings")
    .select("value")
    .eq("key", "certificate_layout")
    .maybeSingle();
  let raw: any = data?.value;
  if (typeof raw === "string") {
    try { raw = JSON.parse(raw); } catch { raw = null; }
  }
  if (!raw || typeof raw !== "object") return { ...DEFAULT_CERTIFICATE_LAYOUT };
  return {
    name: parseFieldLayout(raw.name, DEFAULT_CERTIFICATE_LAYOUT.name),
    className: parseFieldLayout(raw.className, DEFAULT_CERTIFICATE_LAYOUT.className),
    event: parseFieldLayout(raw.event, DEFAULT_CERTIFICATE_LAYOUT.event),
    during: parseFieldLayout(raw.during, DEFAULT_CERTIFICATE_LAYOUT.during),
    title: parseFieldLayout(raw.title, DEFAULT_CERTIFICATE_LAYOUT.title),
    description: parseFieldLayout(raw.description, DEFAULT_CERTIFICATE_LAYOUT.description),

    nameHindi: parseFieldLayout(raw.nameHindi, DEFAULT_CERTIFICATE_LAYOUT.nameHindi),
    classHindi: parseFieldLayout(raw.classHindi, DEFAULT_CERTIFICATE_LAYOUT.classHindi),
    eventHindi: parseFieldLayout(raw.eventHindi, DEFAULT_CERTIFICATE_LAYOUT.eventHindi),
    titleHindi: parseFieldLayout(raw.titleHindi, DEFAULT_CERTIFICATE_LAYOUT.titleHindi),

    commonText: parseFieldLayout(raw.commonText, DEFAULT_CERTIFICATE_LAYOUT.commonText),
    date: parseFieldLayout(raw.date, DEFAULT_CERTIFICATE_LAYOUT.date),
    certNumber: parseFieldLayout(raw.certNumber, DEFAULT_CERTIFICATE_LAYOUT.certNumber),
    schoolName: parseFieldLayout(raw.schoolName, DEFAULT_CERTIFICATE_LAYOUT.schoolName),
  };
}

export async function saveCertificateLayout(layout: CertificateLayout): Promise<void> {
  const { error } = await supabase.from("system_settings").upsert(
    { key: "certificate_layout", value: layout as any },
    { onConflict: "key" }
  );
  if (error) throw error;
}

export async function fetchCertificateCommonText(): Promise<string> {
  const { data } = await supabase
    .from("system_settings")
    .select("value")
    .eq("key", "certificate_common_text")
    .maybeSingle();
  if (!data?.value) return "";
  return parseJsonSetting(data.value).replace(/^"|"$/g, "");
}

export async function saveCertificateCommonText(text: string): Promise<void> {
  const { error } = await supabase.from("system_settings").upsert(
    [{ key: "certificate_common_text", value: text as any }],
    { onConflict: "key" }
  );
  if (error) throw error;
}



export interface DevMessageSettings {
  enable: boolean;
  title: string;
  message: string;
  linkUrl?: string;
  linkText?: string;
  imageUrl?: string;
}

export const DEFAULT_DEV_MESSAGE: DevMessageSettings = {
  enable: false,
  title: "News & Updates",
  message: "Welcome to the digital library!",
  linkUrl: "",
  linkText: "",
  imageUrl: "",
};

export async function fetchDevMessageSettings(): Promise<DevMessageSettings> {
  const { data } = await supabase
    .from("system_settings")
    .select("key, value")
    .in("key", ["dev_message_enabled", "dev_message_title", "dev_message_body", "dev_message_link_url", "dev_message_link_text", "dev_message_image_url"]);

  const settings = { ...DEFAULT_DEV_MESSAGE };
  (data || []).forEach((row) => {
    if (row.key === "dev_message_enabled") {
      const val = parseJsonSetting(row.value);
      settings.enable = String(val) === "true";
    }
    if (row.key === "dev_message_title") settings.title = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "dev_message_body") settings.message = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "dev_message_link_url") settings.linkUrl = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "dev_message_link_text") settings.linkText = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "dev_message_image_url") settings.imageUrl = parseJsonSetting(row.value).replace(/^"|"$/g, "");
  });
  return settings;
}

export interface GamesScheduleSettings {
  enable: boolean;
  start: string;
  end: string;
}

export const DEFAULT_GAMES_SCHEDULE: GamesScheduleSettings = {
  enable: false,
  start: "09:00",
  end: "17:00",
};

export async function fetchGamesScheduleSettings(): Promise<GamesScheduleSettings> {
  const { data } = await supabase
    .from("system_settings")
    .select("key, value")
    .in("key", ["enable_games_schedule", "games_schedule_start", "games_schedule_end"]);

  const settings = { ...DEFAULT_GAMES_SCHEDULE };
  (data || []).forEach((row) => {
    if (row.key === "enable_games_schedule") {
      const val = parseJsonSetting(row.value);
      settings.enable = String(val) === "true";
    }
    if (row.key === "games_schedule_start") settings.start = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "games_schedule_end") settings.end = parseJsonSetting(row.value).replace(/^"|"$/g, "");
  });
  return settings;
}

export async function fetchDownloadUrls(): Promise<{ apkUrl: string; exeUrl: string }> {
  const { data } = await supabase.from("system_settings").select("key, value").in("key", ["download_apk_url", "download_exe_url"]);
  let apkUrl = "";
  let exeUrl = "";
  (data || []).forEach((row) => {
    if (row.key === "download_apk_url") apkUrl = parseJsonSetting(row.value).replace(/^"|"$/g, "");
    if (row.key === "download_exe_url") exeUrl = parseJsonSetting(row.value).replace(/^"|"$/g, "");
  });
  return { apkUrl, exeUrl };
}

export async function fetchGoogleAiApiKey(): Promise<string> {
  const { data } = await supabase.from("system_settings").select("value").eq("key", "google_ai_api_key").maybeSingle();
  if (!data?.value) return "";
  return parseJsonSetting(data.value).replace(/^"|"$/g, "");
}

export async function fetchGlobalNewsColor(): Promise<string> {
  const { data } = await supabase.from("system_settings").select("value").eq("key", "global_news_color").maybeSingle();
  if (!data?.value) return "blue"; // default color
  return parseJsonSetting(data.value).replace(/^"|"$/g, "");
}

export async function fetchLibraryBotVisible(): Promise<boolean> {
  const { data } = await supabase.from("system_settings").select("value").eq("key", "library_bot_visible").maybeSingle();
  if (!data?.value) return true; // Default to visible
  const val = parseJsonSetting(data.value);
  return String(val) === "true";
}

export async function fetchPointsPerReview(): Promise<number> {
  try {
    const { data } = await supabase
      .from("system_settings")
      .select("value")
      .eq("key", "points_per_review")
      .maybeSingle();
    if (data?.value != null) {
      return parseNumberSetting(data.value, 15);
    }
  } catch (e) {
    console.warn("Could not fetch points_per_review setting:", e);
  }
  return 15;
}

export async function fetchPointsPerAvatarUpload(): Promise<number> {
  try {
    const { data } = await supabase
      .from("system_settings")
      .select("value")
      .eq("key", "points_per_avatar_upload")
      .maybeSingle();
    if (data?.value != null) {
      return parseNumberSetting(data.value, 50);
    }
  } catch (e) {
    console.warn("Could not fetch points_per_avatar_upload setting:", e);
  }
  return 50;
}

