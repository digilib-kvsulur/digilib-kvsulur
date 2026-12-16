import { supabase } from "@/integrations/supabase/client";
import { NOTIFICATION_PAGE_SIZE, type AppNotification } from "./types";

/** Turn a Supabase/PostgREST error into something safe to surface in the UI. */
export function notificationErrorMessage(error: unknown): string {
  const message =
    typeof error === "string"
      ? error
      : error && typeof error === "object" && "message" in error
        ? String((error as { message?: unknown }).message ?? "")
        : "";
  if (message.includes("rate limit")) return "You're sending notifications too quickly. Try again later.";
  if (message.toLowerCase().includes("failed to fetch")) return "Network unavailable. Check your connection and retry.";
  return message || "Something went wrong. Please try again.";
}

interface FeedOptions {
  limit?: number;
  /** Cursor: only notifications older than this row are returned. */
  before?: string | null;
  beforeId?: string | null;
  onlyUnread?: boolean;
}

/**
 * Per-user inbox. Broadcasts (target_user_id IS NULL) and notifications
 * addressed to the signed-in user are merged, newest first, with read state
 * resolved for this user only.
 */
export async function fetchNotificationFeed(options: FeedOptions = {}): Promise<AppNotification[]> {
  const { limit = NOTIFICATION_PAGE_SIZE, before = null, beforeId = null, onlyUnread = false } = options;
  const { data, error } = await supabase.rpc("notification_feed" as any, {
    p_limit: limit,
    p_before: before,
    p_before_id: beforeId,
    p_only_unread: onlyUnread,
  } as any);
  if (error) throw error;
  return (Array.isArray(data) ? data : []) as AppNotification[];
}

export async function fetchUnreadNotificationCount(): Promise<number> {
  const { data, error } = await supabase.rpc("notification_unread_count" as any);
  if (error) throw error;
  const count = typeof data === "number" ? data : Number(data ?? 0);
  return Number.isFinite(count) && count > 0 ? count : 0;
}

export async function markNotificationsRead(ids: string[]): Promise<void> {
  if (!ids.length) return;
  const { error } = await supabase.rpc("notification_mark_read" as any, { p_ids: ids } as any);
  if (error) throw error;
}

export async function markAllNotificationsRead(): Promise<void> {
  const { error } = await supabase.rpc("notification_mark_all_read" as any);
  if (error) throw error;
}

/** Notify librarians/teachers (used by student-initiated reports). */
export async function notifyAdmins(title: string, message: string, type = "warning"): Promise<number> {
  const { data, error } = await supabase.rpc("notify_admins" as any, {
    p_title: title,
    p_message: message,
    p_type: type,
  } as any);
  if (error) throw error;
  return typeof data === "number" ? data : 0;
}

/** Admin housekeeping: prune notifications older than `days`. */
export async function purgeOldNotifications(days = 180): Promise<number> {
  const { data, error } = await supabase.rpc("notification_purge_old" as any, { p_days: days } as any);
  if (error) throw error;
  return typeof data === "number" ? data : 0;
}
