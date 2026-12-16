import React, { createContext, useCallback, useContext, useEffect, useRef, useState } from "react";
import { useNavigate } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "sonner";
import { usePushSubscription } from "@/hooks/usePushSubscription";
import PWANotificationPrompt from "@/components/pwa/PWANotificationPrompt";
import {
  fetchNotificationFeed,
  fetchUnreadNotificationCount,
  markAllNotificationsRead,
  markNotificationsRead,
  notificationErrorMessage,
} from "@/features/notifications/api";
import {
  NOTIFICATION_PAGE_SIZE,
  type AppNotification,
  type RealtimeNotificationRow,
} from "@/features/notifications/types";

interface NotificationsContextType {
  /** Inbox for the signed-in user, newest first. */
  notifications: AppNotification[];
  /** Server-side unread count (accurate across devices). */
  unreadCount: number;
  loading: boolean;
  loadingMore: boolean;
  hasMore: boolean;
  error: string | null;
  refresh: () => Promise<void>;
  loadMore: (options?: { onlyUnread?: boolean }) => Promise<void>;
  markRead: (ids: string[]) => Promise<void>;
  markAllRead: () => Promise<void>;
  requestPermission: () => Promise<NotificationPermission | null>;
  triggerTestNotification: () => void;
}

const NotificationsContext = createContext<NotificationsContextType>({
  notifications: [],
  unreadCount: 0,
  loading: false,
  loadingMore: false,
  hasMore: false,
  error: null,
  refresh: async () => {},
  loadMore: async () => {},
  markRead: async () => {},
  markAllRead: async () => {},
  requestPermission: async () => null,
  triggerTestNotification: () => {},
});

export const useGlobalNotifications = () => useContext(NotificationsContext);

/** Resolve an in-app action link into a navigation target. */
export function resolveNotificationTarget(link: string | null | undefined): string | null {
  if (!link) return null;
  const trimmed = link.trim();
  if (!trimmed) return null;
  if (/^https?:\/\//i.test(trimmed)) return trimmed;
  return trimmed.startsWith("/") ? trimmed : `/${trimmed}`;
}

// Audio chime using Web Audio API (no external asset needed)
export const playNotificationChime = () => {
  try {
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();
    const now = ctx.currentTime;
    const osc1 = ctx.createOscillator();
    const osc2 = ctx.createOscillator();
    const gain = ctx.createGain();

    osc1.type = "sine";
    osc1.frequency.setValueAtTime(587.33, now); // D5
    osc1.frequency.exponentialRampToValueAtTime(880, now + 0.12); // A5

    osc2.type = "sine";
    osc2.frequency.setValueAtTime(880, now + 0.12);

    gain.gain.setValueAtTime(0.15, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.35);

    osc1.connect(gain);
    osc2.connect(gain);
    gain.connect(ctx.destination);

    osc1.start(now);
    osc1.stop(now + 0.12);
    osc2.start(now + 0.12);
    osc2.stop(now + 0.35);
    osc1.addEventListener("ended", () => void ctx.close().catch(() => {}));
  } catch {
    // Ignore audio autoplay restrictions
  }
};

// Universal System/Push Notification (works across Android Chrome, PWAs, and Desktop)
export const showSystemPushNotification = async (
  title: string,
  options: {
    body?: string;
    icon?: string;
    badge?: string;
    action_link?: string | null;
    tag?: string;
  } = {}
) => {
  if (!("Notification" in window) || Notification.permission !== "granted") {
    return false;
  }

  const iconUrl = options.icon || "/pwa-192x192.png";
  const badgeUrl = options.badge || "/pwa-192x192.png";
  const target = resolveNotificationTarget(options.action_link) || "/";
  const notifOptions = {
    body: options.body || "You have a new update from KV Sulur DLMS.",
    icon: iconUrl,
    badge: badgeUrl,
    tag: options.tag || `notif-${Date.now()}`,
    data: { url: target },
    // Vibration pattern for mobile phones (supported on Android; not in TS lib)
    vibrate: [200, 100, 200, 100, 200],
  } as NotificationOptions;

  // 1. ServiceWorker showNotification — REQUIRED for Android Chrome & Installed PWAs
  // calling `new Notification()` on Android throws TypeError: Illegal constructor!
  if ("serviceWorker" in navigator) {
    try {
      const reg = await navigator.serviceWorker.ready;
      if (reg && "showNotification" in reg) {
        await reg.showNotification(title, notifOptions);
        return true;
      }
    } catch (swErr) {
      console.warn("ServiceWorker showNotification failed, trying fallback:", swErr);
    }
  }

  // 2. Desktop Browser fallback (where new Notification() is supported in window context)
  try {
    new Notification(title, notifOptions);
    return true;
  } catch (desktopErr) {
    console.warn("Desktop Notification constructor failed:", desktopErr);
  }

  return false;
};

export const GlobalNotificationsProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const navigate = useNavigate();
  const [userId, setUserId] = useState<string | null>(null);
  const currentUserId = useRef<string | null>(null);
  const [notifications, setNotifications] = useState<AppNotification[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [loading, setLoading] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [hasMore, setHasMore] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Refs keep realtime callbacks and async work reading fresh state.
  const notificationsRef = useRef<AppNotification[]>([]);
  const loadingRef = useRef(false);
  const seenNotifKeys = useRef<Map<string, number>>(new Map());
  const unreadCountRequests = useRef<Map<string, Promise<void>>>(new Map());

  const setFeed = useCallback((updater: (prev: AppNotification[]) => AppNotification[]) => {
    setNotifications((prev) => {
      const next = updater(prev);
      notificationsRef.current = next;
      return next;
    });
  }, []);

  // Auto-subscribe to Web Push and Native Capacitor Push
  usePushSubscription(userId);

  const refreshUnreadCount = useCallback(async (uid: string) => {
    const existing = unreadCountRequests.current.get(uid);
    if (existing) return existing;
    const request = (async () => {
      try {
        const count = await fetchUnreadNotificationCount();
        // A previous user's in-flight response must not overwrite the current badge.
        if (currentUserId.current === uid) setUnreadCount(count);
      } catch (e) {
        console.warn("Could not fetch unread notification count:", e);
      }
    })();
    unreadCountRequests.current.set(uid, request);
    try {
      await request;
    } finally {
      if (unreadCountRequests.current.get(uid) === request) unreadCountRequests.current.delete(uid);
    }
  }, []);

  const loadFeed = useCallback(
    async (uid: string) => {
      if (loadingRef.current) return;
      loadingRef.current = true;
      setLoading(true);
      setError(null);
      try {
        const rows = await fetchNotificationFeed({ limit: NOTIFICATION_PAGE_SIZE });
        if (currentUserId.current !== uid) return;
        setFeed(() => rows);
        setHasMore(rows.length >= NOTIFICATION_PAGE_SIZE);
      } catch (e) {
        if (currentUserId.current !== uid) return;
        console.warn("Could not load notifications:", e);
        setError(notificationErrorMessage(e));
      } finally {
        loadingRef.current = false;
        setLoading(false);
      }
    },
    [setFeed]
  );

  const refresh = useCallback(async () => {
    const uid = currentUserId.current;
    if (!uid) return;
    await Promise.all([loadFeed(uid), refreshUnreadCount(uid)]);
  }, [loadFeed, refreshUnreadCount]);

  const loadMore = useCallback(
    async (options: { onlyUnread?: boolean } = {}) => {
      const uid = currentUserId.current;
      if (!uid || loadingRef.current) return;
      const oldest = notificationsRef.current[notificationsRef.current.length - 1];
      if (!oldest) return;
      loadingRef.current = true;
      setLoadingMore(true);
      try {
        const rows = await fetchNotificationFeed({
          limit: NOTIFICATION_PAGE_SIZE,
          before: oldest.created_at,
          beforeId: oldest.id,
          onlyUnread: options.onlyUnread === true,
        });
        if (currentUserId.current !== uid) return;
        setFeed((prev) => {
          const known = new Set(prev.map((item) => item.id));
          return [...prev, ...rows.filter((row) => !known.has(row.id))];
        });
        setHasMore(rows.length >= NOTIFICATION_PAGE_SIZE);
      } catch (e) {
        console.warn("Could not load more notifications:", e);
        toast.error(notificationErrorMessage(e));
      } finally {
        loadingRef.current = false;
        setLoadingMore(false);
      }
    },
    [setFeed]
  );

  const markRead = useCallback(
    async (ids: string[]) => {
      const uid = currentUserId.current;
      if (!uid || !ids.length) return;
      const pending = new Set(
        ids.filter((id) => notificationsRef.current.some((item) => item.id === id && !item.is_read))
      );
      if (!pending.size) return;

      setFeed((prev) => prev.map((item) => (pending.has(item.id) ? { ...item, is_read: true } : item)));
      setUnreadCount((prev) => Math.max(0, prev - pending.size));

      try {
        await markNotificationsRead([...pending]);
        await refreshUnreadCount(uid);
      } catch (e) {
        toast.error(notificationErrorMessage(e));
        await refresh();
      }
    },
    [refresh, refreshUnreadCount, setFeed]
  );

  const markAllRead = useCallback(async () => {
    const uid = currentUserId.current;
    if (!uid) return;
    const hadUnread = notificationsRef.current.some((item) => !item.is_read) || unreadCount > 0;
    if (!hadUnread) return;

    setFeed((prev) => prev.map((item) => (item.is_read ? item : { ...item, is_read: true })));
    setUnreadCount(0);

    try {
      await markAllNotificationsRead();
      await refreshUnreadCount(uid);
    } catch (e) {
      toast.error(notificationErrorMessage(e));
      await refresh();
    }
  }, [refresh, refreshUnreadCount, setFeed, unreadCount]);

  // Track auth state.
  useEffect(() => {
    supabase.auth.getSession().then(({ data: { session } }) => {
      const uid = session?.user?.id || null;
      currentUserId.current = uid;
      setUserId(uid);
      if (uid) void refresh();
    });

    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
      const uid = session?.user?.id || null;
      currentUserId.current = uid;
      setUserId(uid);
      seenNotifKeys.current.clear();
      if (uid) {
        void refresh();
      } else {
        setFeed(() => []);
        setUnreadCount(0);
        setHasMore(false);
        setError(null);
      }
    });

    return () => subscription.unsubscribe();
  }, [refresh, setFeed]);

  // Realtime: INSERT/UPDATE/DELETE on the notifications table.
  useEffect(() => {
    if (!userId) return;

    const channelName = `global_realtime_notifs_${userId}_${Math.random().toString(36).slice(2, 7)}`;
    const channel = supabase
      .channel(channelName)
      .on(
        "postgres_changes",
        { event: "INSERT", schema: "public", table: "notifications" },
        async (payload) => {
          const newNotif = payload.new as RealtimeNotificationRow;
          const isRelevant = !newNotif.target_user_id || newNotif.target_user_id === userId;
          if (!isRelevant) return;

          // Deduplication: the same row can arrive twice (realtime + refetch).
          const dedupKey = newNotif.id || `${newNotif.title}__${newNotif.message}`;
          const now = Date.now();
          for (const [key, timestamp] of seenNotifKeys.current.entries()) {
            if (now - timestamp > 30000) seenNotifKeys.current.delete(key);
          }
          if (seenNotifKeys.current.has(dedupKey)) return;
          seenNotifKeys.current.set(dedupKey, now);

          const created: AppNotification = {
            id: newNotif.id,
            title: newNotif.title || "Library notification",
            message: newNotif.message || "",
            type: newNotif.type || "info",
            is_read: newNotif.is_read === true,
            created_at: newNotif.created_at || new Date().toISOString(),
            image_url: newNotif.image_url || null,
            action_link: newNotif.action_link || null,
            target_user_id: newNotif.target_user_id || null,
          };

          // A realtime INSERT can race the initial feed fetch, so only bump the
          // badge when the row is genuinely new to this client.
          const alreadyKnown = notificationsRef.current.some((item) => item.id === created.id);

          setFeed((prev) => {
            if (prev.some((item) => item.id === created.id)) return prev;
            return [created, ...prev].slice(0, 200);
          });

          if (!created.is_read && !alreadyKnown) setUnreadCount((prev) => prev + 1);
          playNotificationChime();

          const target = resolveNotificationTarget(created.action_link);

          // Avoid double system notifications: the Web Push service worker
          // already displays one when the tab is not visible.
          if (document.visibilityState !== "visible") {
            await showSystemPushNotification(created.title, {
              body: created.message,
              icon: created.image_url || "/pwa-192x192.png",
              badge: "/pwa-192x192.png",
              action_link: target,
              tag: `notif-${created.id}`,
            });
            return;
          }

          toast(created.title, {
            description: created.message,
            action: target
              ? {
                  label: "View",
                  onClick: () => {
                    void markRead([created.id]);
                    if (/^https?:\/\//i.test(target)) window.open(target, "_blank", "noopener,noreferrer");
                    else navigate(target);
                  },
                }
              : undefined,
            duration: 6000,
          });
        }
      )
      .on(
        "postgres_changes",
        { event: "UPDATE", schema: "public", table: "notifications" },
        (payload) => {
          const updated = payload.new as RealtimeNotificationRow;
          setFeed((prev) =>
            prev.map((item) =>
              item.id === updated.id
                ? {
                    ...item,
                    title: updated.title || item.title,
                    message: updated.message || item.message,
                    type: updated.type || item.type,
                    image_url: updated.image_url ?? item.image_url,
                    action_link: updated.action_link ?? item.action_link,
                  }
                : item
            )
          );
        }
      )
      .on(
        "postgres_changes",
        { event: "DELETE", schema: "public", table: "notifications" },
        (payload) => {
          const removed = payload.old as { id?: string };
          if (!removed?.id) return;
          setFeed((prev) => prev.filter((item) => item.id !== removed.id));
        }
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, [markRead, navigate, setFeed, userId]);

  // Reconcile the badge when the tab regains focus (another device may have
  // read or received notifications while this one was in the background).
  useEffect(() => {
    if (!userId) return;
    const sync = () => {
      if (document.visibilityState !== "visible") return;
      void refreshUnreadCount(userId);
    };
    window.addEventListener("focus", sync);
    document.addEventListener("visibilitychange", sync);
    return () => {
      window.removeEventListener("focus", sync);
      document.removeEventListener("visibilitychange", sync);
    };
  }, [refreshUnreadCount, userId]);

  const requestPermission = async (): Promise<NotificationPermission | null> => {
    if (!("Notification" in window)) return null;
    try {
      const perm = await Notification.requestPermission();
      return perm;
    } catch {
      return null;
    }
  };

  const triggerTestNotification = async () => {
    playNotificationChime();

    // Request permission if not yet decided
    if ("Notification" in window) {
      if (Notification.permission === "default") {
        await Notification.requestPermission();
      }
      if (Notification.permission === "granted") {
        await showSystemPushNotification("🔔 KV Sulur DLMS Notification Test", {
          body: "PWA push notification pipeline is active and working on your device!",
          icon: "/pwa-192x192.png",
          badge: "/pwa-192x192.png",
          action_link: "/",
        });
      }
    }

    toast.success("🔔 Test Notification Triggered!", {
      description: "Push notification sound & toast pipeline operational.",
    });
  };

  return (
    <NotificationsContext.Provider
      value={{
        notifications,
        unreadCount,
        loading,
        loadingMore,
        hasMore,
        error,
        refresh,
        loadMore,
        markRead,
        markAllRead,
        requestPermission,
        triggerTestNotification,
      }}
    >
      <PWANotificationPrompt userId={userId} />
      <div aria-live="polite" aria-atomic="true" className="sr-only">
        {unreadCount > 0 ? `${unreadCount} unread notification${unreadCount === 1 ? "" : "s"}` : ""}
      </div>
      {children}
    </NotificationsContext.Provider>
  );
};
