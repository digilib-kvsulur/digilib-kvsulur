import { useCallback, useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { useToast } from "@/hooks/use-toast";
import {
  ArrowLeftRight,
  Check,
  Clock,
  Gift,
  Loader2,
  Plus,
  RefreshCw,
  X,
} from "lucide-react";
import {
  friendlyTradeError,
  listFriendTrades,
  RARITY_BADGE_CLASS,
  respondFriendTrade,
} from "./api";
import CreateTradeDialog from "./CreateTradeDialog";
import type { FriendTrade, FriendTradeListResponse, TradeAction, TradeItemSnapshot } from "./types";

interface FriendTradesPanelProps {
  currentPoints: number;
  onTradeChanged?: () => void;
  onPendingCountChange?: (count: number) => void;
}

const STATUS_STYLE: Record<string, string> = {
  pending: "border-amber-300 bg-amber-50 text-amber-800 dark:border-amber-800 dark:bg-amber-950/40 dark:text-amber-300",
  accepted: "border-emerald-300 bg-emerald-50 text-emerald-800 dark:border-emerald-800 dark:bg-emerald-950/40 dark:text-emerald-300",
  declined: "border-rose-300 bg-rose-50 text-rose-800 dark:border-rose-800 dark:bg-rose-950/40 dark:text-rose-300",
  cancelled: "border-slate-300 bg-slate-100 text-slate-700 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-300",
  expired: "border-zinc-300 bg-zinc-100 text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-400",
};

function timeLeftLabel(expiresAt: string): string {
  const diffMs = new Date(expiresAt).getTime() - Date.now();
  if (diffMs <= 0) return "Expired";
  const hours = Math.floor(diffMs / 3_600_000);
  if (hours >= 24) return `${Math.floor(hours / 24)}d ${hours % 24}h left`;
  if (hours >= 1) return `${hours}h left`;
  return `${Math.max(1, Math.floor(diffMs / 60_000))}m left`;
}

function renderSideContents(xp: number, items: TradeItemSnapshot[], emptyLabel: string) {
  if (xp === 0 && items.length === 0) {
    return <span className="text-xs italic text-muted-foreground">{emptyLabel}</span>;
  }
  return (
    <div className="flex flex-wrap items-center gap-1.5">
      {xp > 0 && (
        <Badge className="bg-amber-500/15 text-amber-800 border border-amber-400/40 text-[11px] font-black tabular-nums dark:text-amber-300">
          {xp.toLocaleString("en-IN")} XP
        </Badge>
      )}
      {items.map((item) => (
        <Badge
          key={item.purchase_id}
          variant="outline"
          className={`text-[10px] font-bold ${RARITY_BADGE_CLASS[item.rarity] || RARITY_BADGE_CLASS.common}`}
        >
          {item.name.replace(/\s*\(animated\)$/i, "")}
        </Badge>
      ))}
    </div>
  );
}

export default function FriendTradesPanel({
  currentPoints,
  onTradeChanged,
  onPendingCountChange,
}: FriendTradesPanelProps) {
  const { toast } = useToast();
  const [data, setData] = useState<FriendTradeListResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [tab, setTab] = useState<"incoming" | "outgoing" | "history">("incoming");
  const [busyId, setBusyId] = useState<string | null>(null);
  const [createOpen, setCreateOpen] = useState(false);
  const [confirmAccept, setConfirmAccept] = useState<FriendTrade | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const response = await listFriendTrades("all", 60);
      setData(response);
      onPendingCountChange?.(response.incoming_pending || 0);
    } catch (err) {
      setError(friendlyTradeError(err));
    } finally {
      setLoading(false);
    }
  }, [onPendingCountChange]);

  useEffect(() => {
    void load();
  }, [load]);

  const handleAction = async (trade: FriendTrade, action: TradeAction) => {
    if (busyId) return;
    setBusyId(trade.id);
    try {
      const result = await respondFriendTrade(trade.id, action);
      if (!result.ok) {
        toast({
          title: "Action failed",
          description: result.error || "Could not update trade.",
          variant: "destructive",
        });
        await load();
        return;
      }
      toast({
        title:
          action === "accept"
            ? trade.is_gift
              ? "Gift claimed!"
              : "Trade accepted!"
            : action === "decline"
              ? "Trade declined"
              : "Trade cancelled",
        description:
          action === "accept"
            ? "Your balance, inventory, and point history have been updated."
            : undefined,
      });
      setConfirmAccept(null);
      await load();
      onTradeChanged?.();
    } catch (err) {
      toast({
        title: "Action failed",
        description: friendlyTradeError(err),
        variant: "destructive",
      });
    } finally {
      setBusyId(null);
    }
  };

  const incoming = (data?.trades || []).filter(
    (t) => t.direction === "incoming" && t.status === "pending"
  );
  const outgoing = (data?.trades || []).filter(
    (t) => t.direction === "outgoing" && t.status === "pending"
  );
  const history = (data?.trades || []).filter((t) => t.status !== "pending");
  const visible = tab === "incoming" ? incoming : tab === "outgoing" ? outgoing : history;

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h3 className="flex items-center gap-2 text-sm font-black text-foreground">
            <ArrowLeftRight className="h-4 w-4 text-primary" />
            Friend Trades & Gifts
          </h3>
          <p className="text-[11px] text-muted-foreground">
            {data
              ? `${data.daily_used}/${data.daily_limit} completed today · Max ${data.max_xp_per_side.toLocaleString("en-IN")} XP & ${data.max_items_per_side} items per side`
              : "Swap spendable XP or cosmetics with accepted friends."}
          </p>
        </div>
        <div className="flex items-center gap-1.5">
          <Button
            type="button"
            variant="outline"
            size="icon"
            className="h-8 w-8 rounded-xl"
            aria-label="Refresh trades"
            onClick={() => void load()}
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
          <Button
            type="button"
            size="sm"
            className="h-8 gap-1 rounded-xl text-xs font-bold"
            onClick={() => setCreateOpen(true)}
          >
            <Plus className="h-3.5 w-3.5" /> New Trade
          </Button>
        </div>
      </div>

      <div role="group" aria-label="Trade filter" className="grid grid-cols-3 gap-1.5 rounded-xl bg-muted/50 p-1">
        <button
          type="button"
          onClick={() => setTab("incoming")}
          className={`rounded-lg px-2 py-1.5 text-xs font-bold transition-colors ${
            tab === "incoming" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"
          }`}
        >
          Incoming{incoming.length > 0 ? ` (${incoming.length})` : ""}
        </button>
        <button
          type="button"
          onClick={() => setTab("outgoing")}
          className={`rounded-lg px-2 py-1.5 text-xs font-bold transition-colors ${
            tab === "outgoing" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"
          }`}
        >
          Sent{outgoing.length > 0 ? ` (${outgoing.length})` : ""}
        </button>
        <button
          type="button"
          onClick={() => setTab("history")}
          className={`rounded-lg px-2 py-1.5 text-xs font-bold transition-colors ${
            tab === "history" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"
          }`}
        >
          History
        </button>
      </div>

      {loading ? (
        <div className="flex items-center justify-center gap-2 py-10 text-xs text-muted-foreground">
          <Loader2 className="h-4 w-4 animate-spin" /> Loading trades…
        </div>
      ) : error ? (
        <div className="rounded-2xl border border-destructive/30 bg-destructive/5 p-5 text-center text-xs text-destructive">
          <p>{error}</p>
          <Button variant="outline" size="sm" className="mt-3" onClick={() => void load()}>
            Try again
          </Button>
        </div>
      ) : visible.length === 0 ? (
        <div className="rounded-2xl border border-dashed border-border p-6 text-center text-xs text-muted-foreground">
          {tab === "incoming"
            ? "No incoming trade offers right now."
            : tab === "outgoing"
              ? "You haven't sent any open trade offers yet."
              : "No completed or closed trades yet."}
        </div>
      ) : (
        <div className="space-y-2.5">
          {visible.map((trade) => {
            const isIncoming = trade.direction === "incoming";
            const peerName = isIncoming ? trade.initiator_name : trade.recipient_name;
            const peerClass = isIncoming ? trade.initiator_class : trade.recipient_class;
            // From the viewer's perspective:
            const youGiveXp = isIncoming ? trade.requested_xp : trade.offered_xp;
            const youGiveItems = isIncoming ? trade.requested_items : trade.offered_items;
            const youGetXp = isIncoming ? trade.offered_xp : trade.requested_xp;
            const youGetItems = isIncoming ? trade.offered_items : trade.requested_items;

            return (
              <article
                key={trade.id}
                className="space-y-2.5 rounded-2xl border border-border/80 bg-card p-3.5 shadow-sm"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex min-w-0 items-center gap-2">
                    <div className={`grid h-8 w-8 shrink-0 place-items-center rounded-xl ${
                      trade.is_gift ? "bg-fuchsia-500/15 text-fuchsia-600" : "bg-primary/10 text-primary"
                    }`}>
                      {trade.is_gift ? <Gift className="h-4 w-4" /> : <ArrowLeftRight className="h-4 w-4" />}
                    </div>
                    <div className="min-w-0">
                      <p className="truncate text-xs font-black text-foreground">
                        {isIncoming ? "From" : "To"} {peerName}
                        {peerClass ? <span className="ml-1 font-normal text-muted-foreground">· Class {peerClass}</span> : null}
                      </p>
                      <p className="text-[10px] text-muted-foreground">
                        {trade.is_gift ? "Gift offer" : "Trade swap"} ·{" "}
                        {new Date(trade.created_at).toLocaleString("en-IN", { dateStyle: "medium", timeStyle: "short" })}
                      </p>
                    </div>
                  </div>
                  <div className="flex items-center gap-1.5">
                    {trade.status === "pending" && (
                      <span className="inline-flex items-center gap-1 text-[10px] font-semibold text-muted-foreground">
                        <Clock className="h-3 w-3" /> {timeLeftLabel(trade.expires_at)}
                      </span>
                    )}
                    <Badge
                      variant="outline"
                      className={`text-[10px] font-bold capitalize ${STATUS_STYLE[trade.status] || ""}`}
                    >
                      {trade.status}
                    </Badge>
                  </div>
                </div>

                <div className="grid gap-2 sm:grid-cols-2">
                  <div className="rounded-xl border border-rose-200/60 bg-rose-50/40 p-2.5 dark:border-rose-900/40 dark:bg-rose-950/15">
                    <p className="mb-1 text-[10px] font-black uppercase tracking-wide text-rose-700 dark:text-rose-300">
                      You give
                    </p>
                    {renderSideContents(youGiveXp, youGiveItems, "Nothing")}
                  </div>
                  <div className="rounded-xl border border-emerald-200/60 bg-emerald-50/40 p-2.5 dark:border-emerald-900/40 dark:bg-emerald-950/15">
                    <p className="mb-1 text-[10px] font-black uppercase tracking-wide text-emerald-700 dark:text-emerald-300">
                      You get
                    </p>
                    {renderSideContents(youGetXp, youGetItems, "Nothing")}
                  </div>
                </div>

                {trade.message && (
                  <p className="rounded-lg bg-muted/50 px-2.5 py-1.5 text-[11px] italic text-muted-foreground">
                    “{trade.message}”
                  </p>
                )}

                {trade.status === "pending" && (
                  <div className="flex items-center justify-end gap-2 border-t border-border/50 pt-2">
                    {isIncoming ? (
                      <>
                        <Button
                          type="button"
                          size="sm"
                          variant="outline"
                          disabled={busyId !== null}
                          onClick={() => void handleAction(trade, "decline")}
                          className="h-8 gap-1 rounded-xl text-xs font-bold"
                        >
                          <X className="h-3.5 w-3.5" /> Decline
                        </Button>
                        <Button
                          type="button"
                          size="sm"
                          disabled={busyId !== null || youGiveXp > currentPoints}
                          onClick={() => setConfirmAccept(trade)}
                          className="h-8 gap-1 rounded-xl text-xs font-bold"
                        >
                          {busyId === trade.id ? (
                            <Loader2 className="h-3.5 w-3.5 animate-spin" />
                          ) : (
                            <Check className="h-3.5 w-3.5" />
                          )}
                          {youGiveXp > currentPoints
                            ? "Insufficient XP"
                            : trade.is_gift
                              ? "Accept Gift"
                              : "Accept Trade"}
                        </Button>
                      </>
                    ) : (
                      <Button
                        type="button"
                        size="sm"
                        variant="outline"
                        disabled={busyId !== null}
                        onClick={() => void handleAction(trade, "cancel")}
                        className="h-8 gap-1 rounded-xl text-xs font-bold"
                      >
                        <X className="h-3.5 w-3.5" /> Cancel Offer
                      </Button>
                    )}
                  </div>
                )}
              </article>
            );
          })}
        </div>
      )}

      <CreateTradeDialog
        open={createOpen}
        onOpenChange={setCreateOpen}
        currentPoints={currentPoints}
        onTradeCreated={() => {
          void load();
          onTradeChanged?.();
        }}
      />

      <Dialog
        open={Boolean(confirmAccept)}
        onOpenChange={(open) => {
          if (!open && busyId === null) setConfirmAccept(null);
        }}
      >
        <DialogContent className="w-[calc(100vw-2rem)] max-w-sm rounded-2xl">
          <DialogHeader>
            <DialogTitle className="text-base font-black">
              {confirmAccept?.is_gift ? "Accept Gift?" : "Confirm Trade"}
            </DialogTitle>
            <DialogDescription className="text-xs">
              Trades are final once accepted. Traded XP does not affect leaderboard rankings.
            </DialogDescription>
          </DialogHeader>
          {confirmAccept && (
            <div className="space-y-2 text-xs">
              <div className="rounded-xl border border-rose-200/70 bg-rose-50/50 p-2.5 dark:border-rose-900/40 dark:bg-rose-950/20">
                <p className="mb-1 text-[10px] font-black uppercase text-rose-700 dark:text-rose-300">
                  You give to {confirmAccept.initiator_name}
                </p>
                {renderSideContents(confirmAccept.requested_xp, confirmAccept.requested_items, "Nothing")}
              </div>
              <div className="rounded-xl border border-emerald-200/70 bg-emerald-50/50 p-2.5 dark:border-emerald-900/40 dark:bg-emerald-950/20">
                <p className="mb-1 text-[10px] font-black uppercase text-emerald-700 dark:text-emerald-300">
                  You receive from {confirmAccept.initiator_name}
                </p>
                {renderSideContents(confirmAccept.offered_xp, confirmAccept.offered_items, "Nothing")}
              </div>
            </div>
          )}
          <DialogFooter className="flex-row gap-2 sm:justify-end">
            <Button
              type="button"
              variant="outline"
              disabled={busyId !== null}
              onClick={() => setConfirmAccept(null)}
              className="flex-1 rounded-xl text-xs font-bold sm:flex-none"
            >
              Cancel
            </Button>
            <Button
              type="button"
              disabled={!confirmAccept || busyId !== null}
              onClick={() => confirmAccept && void handleAction(confirmAccept, "accept")}
              className="flex-1 rounded-xl text-xs font-bold sm:flex-none"
            >
              {busyId ? "Processing…" : confirmAccept?.is_gift ? "Accept Gift" : "Confirm Trade"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
