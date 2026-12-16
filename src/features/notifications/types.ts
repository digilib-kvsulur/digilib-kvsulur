/**
 * Shared notification types.
 *
 * The `notifications` table stores one row per recipient, plus rows with a
 * NULL `target_user_id` that are broadcast to everyone. Read state is tracked
 * per user in `notification_reads`, so `is_read` below is always resolved for
 * the signed-in user by the `notification_feed` RPC.
 */
export type NotificationType = "info" | "success" | "warning" | "award" | "points";

export interface AppNotification {
  id: string;
  title: string;
  message: string;
  type: string;
  is_read: boolean;
  created_at: string;
  image_url: string | null;
  action_link: string | null;
  target_user_id: string | null;
}

/** Shape returned by Postgres realtime INSERT payloads on `notifications`. */
export interface RealtimeNotificationRow {
  id: string;
  title: string;
  message: string;
  type?: string | null;
  is_read?: boolean;
  created_at?: string;
  image_url?: string | null;
  action_link?: string | null;
  target_user_id?: string | null;
}

export const NOTIFICATION_PAGE_SIZE = 30;

export const NOTIFICATION_TYPE_LABEL: Record<string, string> = {
  info: "Info",
  success: "Success",
  warning: "Warning",
  award: "Award",
  points: "Points",
};
