import { useCallback, useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { formatDistanceToNow } from "date-fns";
import {
  Bell,
  CheckCheck,
  ExternalLink,
  RefreshCw,
  AlertTriangle,
  CheckCircle2,
  Info,
  Trophy,
  Sparkles,
  Inbox,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import {
  resolveNotificationTarget,
  useGlobalNotifications,
} from "@/components/global/GlobalNotificationsProvider";
import type { AppNotification } from "@/features/notifications/types";

type NotificationFilter = "all" | "unread";

const typeStyles = (type: string) => {
  switch (type) {
    case "warning":
      return { border: "border-l-warning", icon: <AlertTriangle className="h-4 w-4 text-warning" /> };
    case "success":
      return { border: "border-l-success", icon: <CheckCircle2 className="h-4 w-4 text-success" /> };
    case "award":
      return { border: "border-l-amber-500", icon: <Trophy className="h-4 w-4 text-amber-600" /> };
    case "points":
      return { border: "border-l-fuchsia-500", icon: <Sparkles className="h-4 w-4 text-fuchsia-600" /> };
    default:
      return { border: "border-l-primary", icon: <Info className="h-4 w-4 text-primary" /> };
  }
};

const NotificationBell = () => {
  const navigate = useNavigate();
  const {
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
  } = useGlobalNotifications();

  const [open, setOpen] = useState(false);
  const [filter, setFilter] = useState<NotificationFilter>("all");

  // Reconcile with the server every time the panel opens.
  useEffect(() => {
    if (open) void refresh();
  }, [open, refresh]);

  const unread = notifications.filter((n) => !n.is_read);
  const displayed = filter === "unread" ? unread : notifications;

  const openNotification = useCallback(
    (notification: AppNotification) => {
      if (!notification.is_read) void markRead([notification.id]);
      const target = resolveNotificationTarget(notification.action_link);
      if (!target) return;
      setOpen(false);
      if (/^https?:\/\//i.test(target)) {
        window.open(target, "_blank", "noopener,noreferrer");
      } else {
        navigate(target);
      }
    },
    [markRead, navigate]
  );

  const handleLoadMore = () => {
    void loadMore({ onlyUnread: filter === "unread" });
  };

  return (
    <Dialog
      open={open}
      onOpenChange={(nextOpen) => {
        setOpen(nextOpen);
        if (nextOpen) void refresh();
      }}
    >
      <DialogTrigger asChild>
        <Button
          variant="ghost"
          size="icon"
          aria-label={`${unreadCount ? `${unreadCount} unread ` : ""}Notifications`}
          className="relative h-11 w-11 rounded-full hover:bg-primary/10 transition-colors"
        >
          <Bell className="h-5 w-5" />
          {unreadCount > 0 && (
            <span className="absolute -top-0.5 -right-0.5 min-w-[18px] h-[18px] px-1 bg-destructive text-destructive-foreground rounded-full text-[10px] font-extrabold flex items-center justify-center animate-pulse">
              {unreadCount > 99 ? "99+" : unreadCount}
            </span>
          )}
        </Button>
      </DialogTrigger>
      <DialogContent className="w-[94vw] sm:max-w-md max-h-[85vh] p-4 sm:p-6 rounded-2xl flex flex-col gap-3">
        <DialogHeader className="pb-2 border-b border-border/60">
          <div className="flex items-center justify-between gap-2 pr-6">
            <DialogTitle className="flex items-center gap-2 text-base font-bold">
              <Bell className="h-4 w-4 text-primary" /> Notifications
              {unreadCount > 0 && (
                <Badge variant="secondary" className="text-[10px] px-1.5 py-0.2">
                  {unreadCount} new
                </Badge>
              )}
            </DialogTitle>
            <DialogDescription className="sr-only">
              Recent library alerts and account notifications.
            </DialogDescription>
            <div className="flex items-center gap-1">
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7 text-muted-foreground hover:text-primary"
                aria-label="Refresh notifications"
                title="Refresh"
                onClick={() => void refresh()}
                disabled={loading}
              >
                <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
              </Button>
              <Button
                variant="ghost"
                size="sm"
                className="h-7 text-xs text-muted-foreground hover:text-primary px-2"
                onClick={() => void markAllRead()}
                disabled={unreadCount === 0}
              >
                <CheckCheck className="h-3.5 w-3.5 mr-1" /> Mark all read
              </Button>
            </div>
          </div>

          {/* Filter Pills */}
          <div className="flex items-center gap-1.5 pt-2" role="tablist" aria-label="Filter notifications">
            <button
              type="button"
              role="tab"
              aria-selected={filter === "all"}
              onClick={() => setFilter("all")}
              className={`text-xs px-2.5 py-1 rounded-full font-semibold transition-colors ${
                filter === "all"
                  ? "bg-primary text-primary-foreground"
                  : "bg-muted text-muted-foreground hover:text-foreground"
              }`}
            >
              All ({notifications.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={filter === "unread"}
              onClick={() => setFilter("unread")}
              className={`text-xs px-2.5 py-1 rounded-full font-semibold transition-colors ${
                filter === "unread"
                  ? "bg-primary text-primary-foreground"
                  : "bg-muted text-muted-foreground hover:text-foreground"
              }`}
            >
              Unread ({unreadCount > unread.length ? `${unread.length}+` : unread.length})
            </button>
          </div>
        </DialogHeader>

        <div className="space-y-2 overflow-y-auto max-h-[55vh] pr-1 no-scrollbar">
          {error && displayed.length === 0 && (
            <div className="rounded-xl border border-destructive/20 bg-destructive/5 p-4 text-center">
              <p className="text-sm text-muted-foreground">{error}</p>
              <Button
                variant="outline"
                size="sm"
                className="mt-3"
                onClick={() => void refresh()}
                disabled={loading}
              >
                {loading ? "Retrying…" : "Retry"}
              </Button>
            </div>
          )}

          {loading && notifications.length === 0 && !error && (
            <div className="py-8 text-center text-sm text-muted-foreground">Loading notifications…</div>
          )}

          {displayed.length === 0 && !loading && !error && (
            <div className="py-12 text-center text-muted-foreground">
              <Inbox className="h-8 w-8 mx-auto mb-2 opacity-30" />
              <p className="text-sm font-medium">
                {filter === "unread" ? "You're all caught up" : "No notifications yet"}
              </p>
              <p className="text-xs text-muted-foreground/70 mt-0.5">
                Book alerts, replies, badges, and school announcements will appear here.
              </p>
            </div>
          )}

          {displayed.map((notification) => {
            const styles = typeStyles(notification.type);
            return (
              <div
                key={notification.id}
                role={notification.action_link ? "button" : undefined}
                tabIndex={notification.action_link ? 0 : undefined}
                aria-label={notification.action_link ? `Open: ${notification.title}` : undefined}
                onClick={() => openNotification(notification)}
                onKeyDown={(event) => {
                  if (!notification.action_link) return;
                  if (event.key === "Enter" || event.key === " ") {
                    event.preventDefault();
                    openNotification(notification);
                  }
                }}
                className={`w-full text-left p-3 rounded-xl border-l-4 transition-all ${styles.border} ${
                  notification.is_read
                    ? "bg-muted/30 opacity-75"
                    : "bg-primary/5 hover:bg-primary/10 shadow-sm"
                } ${notification.action_link ? "cursor-pointer focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/50" : "cursor-default"}`}
              >
                <div className="flex items-start justify-between gap-2">
                  <p className="text-sm font-semibold text-foreground leading-tight flex items-start gap-1.5">
                    <span className="mt-0.5 shrink-0">{styles.icon}</span>
                    {notification.title}
                  </p>
                  {!notification.is_read && (
                    <span className="w-2 h-2 rounded-full bg-primary shrink-0 mt-1" aria-label="Unread" />
                  )}
                </div>
                <p className="text-xs text-muted-foreground mt-1 leading-relaxed whitespace-pre-wrap">
                  {notification.message}
                </p>
                {notification.image_url && (
                  <div className="mt-2 relative h-28 w-full rounded-lg overflow-hidden border border-border/50">
                    <img
                      src={notification.image_url}
                      alt=""
                      loading="lazy"
                      className="absolute inset-0 w-full h-full object-cover"
                    />
                  </div>
                )}
                <div className="flex items-center justify-between mt-2 pt-1 text-[10px] text-muted-foreground border-t border-border/30">
                  <time dateTime={notification.created_at}>
                    {formatDistanceToNow(new Date(notification.created_at), { addSuffix: true })}
                  </time>
                  {notification.action_link && (
                    <span className="text-primary font-semibold flex items-center gap-0.5">
                      View <ExternalLink className="h-2.5 w-2.5" />
                    </span>
                  )}
                </div>
              </div>
            );
          })}

          {hasMore && displayed.length > 0 && (
            <div className="pt-1 text-center">
              <Button variant="ghost" size="sm" className="text-xs" onClick={handleLoadMore} disabled={loadingMore}>
                {loadingMore ? "Loading…" : "Load older notifications"}
              </Button>
            </div>
          )}
        </div>
      </DialogContent>
    </Dialog>
  );
};

export default NotificationBell;
