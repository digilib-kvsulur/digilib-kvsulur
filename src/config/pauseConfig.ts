export interface PauseConfig {
  enabled: boolean;
  indefinite?: boolean;
  until: string; // ISO 8601 timestamp for full rollout ("everyone gets in")
  displayDate: string; // Human-readable date e.g. "Tuesday, 15 December 2026"
  displayTime: string; // Human-readable time e.g. "12:00 AM IST"
  badge: string;
  title: string;
  subtitle: string;
  paragraphs: string[];
  videoSrc: string;
  videoPoster: string;
  author: string;
  supportEmail: string;
}

export const PAUSE_CONFIG: PauseConfig = {
  enabled: true,
  indefinite: false,
  // Full rollout: everyone has access before 15 December 2026 (IST midnight).
  until: "2026-12-15T00:00:00+05:30",
  displayDate: "Tuesday, 15 December 2026",
  displayTime: "12:00 AM IST",
  badge: "DLMS 2.0 is live",
  title: "DLMS 2.0 has launched 🎉",
  subtitle:
    "The rebuilt digital library is here. Early access is already open for a first group of students and teachers, and everyone else gets in before 15 December.",
  paragraphs: [
    "Your account, borrowing history, points and reading progress all carry over — there is nothing to set up again.",
    "Access has been given to a select group of students and teachers so we can iron out the last rough edges. If you are not in yet, you will be before 15 December.",
    "Watch the launch video to see what is new in DLMS 2.0.",
  ],
  videoSrc: "/launch-video.mp4",
  videoPoster: "/og-image.jpg",
  author: "Team DLMS, PM SHRI KV AFS Sulur",
  supportEmail: "dlms@kvsulur.in",
};

/**
 * Returns true if community pause is currently enabled and the until timestamp has not elapsed.
 */
export function isPauseActive(config: PauseConfig = PAUSE_CONFIG): boolean {
  if (!config.enabled) return false;
  if (config.indefinite) return true;
  const endMs = new Date(config.until).getTime();
  if (Number.isNaN(endMs)) return false;
  return Date.now() < endMs;
}

/**
 * Returns remaining milliseconds until community pause lifts.
 */
export function getPauseRemainingMs(config: PauseConfig = PAUSE_CONFIG): number {
  if (!config.enabled) return 0;
  if (config.indefinite) return Number.POSITIVE_INFINITY;
  const endMs = new Date(config.until).getTime();
  if (Number.isNaN(endMs)) return 0;
  return Math.max(0, endMs - Date.now());
}
