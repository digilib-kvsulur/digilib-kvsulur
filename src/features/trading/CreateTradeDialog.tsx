import { useEffect, useMemo, useState } from "react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { useToast } from "@/hooks/use-toast";
import {
  ArrowLeftRight,
  Check,
  Gift,
  Loader2,
  Lock,
  Sparkles,
  Users,
} from "lucide-react";
import {
  createFriendTrade,
  formatFriendName,
  friendlyTradeError,
  getTradableItems,
  listTradableFriends,
  RARITY_BADGE_CLASS,
} from "./api";
import type { TradableFriend, TradableItem } from "./types";

const MAX_XP_PER_SIDE = 1000;
const MAX_ITEMS_PER_SIDE = 3;
const XP_PRESETS = [0, 50, 100, 250, 500];

interface CreateTradeDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  currentPoints: number;
  initialItemKey?: string | null;
  initialFriendId?: string | null;
  initialMode?: "trade" | "gift";
  onTradeCreated?: () => void;
}

export default function CreateTradeDialog({
  open,
  onOpenChange,
  currentPoints,
  initialItemKey = null,
  initialFriendId = null,
  initialMode = "trade",
  onTradeCreated,
}: CreateTradeDialogProps) {
  const { toast } = useToast();
  const [mode, setMode] = useState<"trade" | "gift">(initialMode);
  const [friends, setFriends] = useState<TradableFriend[]>([]);
  const [friendSearch, setFriendSearch] = useState("");
  const [selectedFriendId, setSelectedFriendId] = useState<string>("");
  const [myItems, setMyItems] = useState<TradableItem[]>([]);
  const [friendItems, setFriendItems] = useState<TradableItem[]>([]);
  const [offeredXp, setOfferedXp] = useState<string>("0");
  const [requestedXp, setRequestedXp] = useState<string>("0");
  const [offeredIds, setOfferedIds] = useState<string[]>([]);
  const [requestedIds, setRequestedIds] = useState<string[]>([]);
  const [message, setMessage] = useState("");
  const [loadingFriends, setLoadingFriends] = useState(false);
  const [loadingItems, setLoadingItems] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (!open) return;
    setMode(initialMode);
    setOfferedXp("0");
    setRequestedXp("0");
    setOfferedIds([]);
    setRequestedIds([]);
    setMessage("");
    setFriendSearch("");
    setError("");

    let cancelled = false;
    setLoadingFriends(true);
    listTradableFriends()
      .then((list) => {
        if (cancelled) return;
        setFriends(list);
        if (initialFriendId && list.some((f) => f.id === initialFriendId)) {
          setSelectedFriendId(initialFriendId);
        } else {
          setSelectedFriendId(list[0]?.id || "");
        }
      })
      .catch((err) => {
        if (!cancelled) setError(friendlyTradeError(err));
      })
      .finally(() => {
        if (!cancelled) setLoadingFriends(false);
      });
    return () => {
      cancelled = true;
    };
  }, [open, initialFriendId, initialMode]);

  useEffect(() => {
    if (!open) return;
    let cancelled = false;
    setLoadingItems(true);
    setRequestedIds([]);
    const friendPromise = selectedFriendId
      ? getTradableItems(selectedFriendId, null)
      : Promise.resolve([]);
    Promise.all([
      getTradableItems(null, selectedFriendId || null),
      friendPromise,
    ])
      .then(([mine, theirs]) => {
        if (cancelled) return;
        setMyItems(mine);
        setFriendItems(theirs);
        if (initialItemKey) {
          const preselected = mine.find(
            (i) =>
              i.item_key === initialItemKey &&
              !i.in_pending_trade &&
              !i.already_owned_by_target
          );
          setOfferedIds(preselected ? [preselected.purchase_id] : []);
        } else {
          setOfferedIds((prev) =>
            prev.filter((id) =>
              mine.some(
                (i) =>
                  i.purchase_id === id &&
                  !i.in_pending_trade &&
                  !i.already_owned_by_target
              )
            )
          );
        }
      })
      .catch((err) => {
        if (!cancelled) setError(friendlyTradeError(err));
      })
      .finally(() => {
        if (!cancelled) setLoadingItems(false);
      });
    return () => {
      cancelled = true;
    };
  }, [open, selectedFriendId, initialItemKey]);

  const filteredFriends = useMemo(() => {
    const q = friendSearch.trim().toLowerCase();
    if (!q) return friends;
    return friends.filter((f) =>
      `${formatFriendName(f)} ${f.student_class || ""}`.toLowerCase().includes(q)
    );
  }, [friends, friendSearch]);

  const selectedFriend = friends.find((f) => f.id === selectedFriendId) || null;
  const parsedOfferedXp = Math.max(0, Math.floor(Number(offeredXp) || 0));
  const parsedRequestedXp = mode === "gift" ? 0 : Math.max(0, Math.floor(Number(requestedXp) || 0));

  const toggleItem = (
    purchaseId: string,
    side: "offered" | "requested"
  ) => {
    if (side === "offered") {
      setOfferedIds((prev) =>
        prev.includes(purchaseId)
          ? prev.filter((id) => id !== purchaseId)
          : prev.length >= MAX_ITEMS_PER_SIDE
            ? prev
            : [...prev, purchaseId]
      );
    } else {
      setRequestedIds((prev) =>
        prev.includes(purchaseId)
          ? prev.filter((id) => id !== purchaseId)
          : prev.length >= MAX_ITEMS_PER_SIDE
            ? prev
            : [...prev, purchaseId]
      );
    }
  };

  const hasOffer = parsedOfferedXp > 0 || offeredIds.length > 0;
  const hasRequest = parsedRequestedXp > 0 || (mode === "trade" && requestedIds.length > 0);
  const canSubmit =
    Boolean(selectedFriendId) &&
    !submitting &&
    (hasOffer || hasRequest) &&
    parsedOfferedXp <= currentPoints &&
    parsedOfferedXp <= MAX_XP_PER_SIDE &&
    parsedRequestedXp <= MAX_XP_PER_SIDE &&
    (mode === "trade" || hasOffer);

  const handleSubmit = async () => {
    if (!canSubmit || !selectedFriendId) return;
    setSubmitting(true);
    setError("");
    try {
      const result = await createFriendTrade({
        recipientId: selectedFriendId,
        offeredXp: parsedOfferedXp,
        requestedXp: mode === "gift" ? 0 : parsedRequestedXp,
        offeredPurchaseIds: offeredIds,
        requestedPurchaseIds: mode === "gift" ? [] : requestedIds,
        message,
      });
      if (!result.ok) {
        setError(result.error || "Could not send trade offer.");
        return;
      }
      toast({
        title: result.is_gift ? "Gift sent!" : "Trade offer sent!",
        description: selectedFriend
          ? `Waiting for ${formatFriendName(selectedFriend)} to respond.`
          : "Waiting for your friend to respond.",
      });
      onTradeCreated?.();
      onOpenChange(false);
    } catch (err) {
      setError(friendlyTradeError(err));
    } finally {
      setSubmitting(false);
    }
  };

  const renderItemPicker = (
    items: TradableItem[],
    selected: string[],
    side: "offered" | "requested",
    emptyText: string
  ) => {
    if (loadingItems) {
      return (
        <div className="flex items-center justify-center gap-2 py-4 text-xs text-muted-foreground">
          <Loader2 className="h-3.5 w-3.5 animate-spin" /> Loading cosmetics…
        </div>
      );
    }
    if (items.length === 0) {
      return <p className="py-3 text-center text-xs text-muted-foreground">{emptyText}</p>;
    }
    return (
      <div className="grid max-h-40 grid-cols-1 gap-1.5 overflow-y-auto pr-1 sm:grid-cols-2">
        {items.map((item) => {
          const isSelected = selected.includes(item.purchase_id);
          const disabledReason = item.in_pending_trade
            ? "In open trade"
            : item.already_owned_by_target
              ? side === "offered"
                ? "Friend owns"
                : "You own"
              : !isSelected && selected.length >= MAX_ITEMS_PER_SIDE
                ? `Max ${MAX_ITEMS_PER_SIDE}`
                : null;
          const disabled = Boolean(disabledReason);
          return (
            <button
              key={item.purchase_id}
              type="button"
              disabled={disabled}
              onClick={() => toggleItem(item.purchase_id, side)}
              className={`flex items-center justify-between gap-2 rounded-xl border px-2.5 py-2 text-left transition-colors ${
                isSelected
                  ? "border-primary bg-primary/10 text-foreground"
                  : disabled
                    ? "cursor-not-allowed border-border/50 bg-muted/40 opacity-60"
                    : "border-border/70 bg-background hover:border-primary/40 hover:bg-muted/40"
              }`}
            >
              <div className="min-w-0 flex-1">
                <p className="truncate text-xs font-bold">{item.name.replace(/\s*\(animated\)$/i, "")}</p>
                <div className="mt-0.5 flex flex-wrap items-center gap-1">
                  <Badge
                    variant="outline"
                    className={`h-4 px-1.5 text-[9px] font-bold capitalize ${RARITY_BADGE_CLASS[item.rarity] || RARITY_BADGE_CLASS.common}`}
                  >
                    {item.rarity}
                  </Badge>
                  {item.equipped && (
                    <span className="text-[9px] font-semibold text-emerald-600 dark:text-emerald-400">
                      Equipped
                    </span>
                  )}
                  {disabledReason && (
                    <span className="inline-flex items-center gap-0.5 text-[9px] font-semibold text-muted-foreground">
                      <Lock className="h-2.5 w-2.5" /> {disabledReason}
                    </span>
                  )}
                </div>
              </div>
              <div
                className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-full border ${
                  isSelected
                    ? "border-primary bg-primary text-primary-foreground"
                    : "border-border"
                }`}
              >
                {isSelected && <Check className="h-3 w-3" />}
              </div>
            </button>
          );
        })}
      </div>
    );
  };

  return (
    <Dialog open={open} onOpenChange={(next) => { if (!submitting) onOpenChange(next); }}>
      <DialogContent className="max-h-[90vh] w-[calc(100vw-1.5rem)] max-w-2xl overflow-y-auto rounded-2xl p-4 sm:p-6">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 text-base font-black sm:text-lg">
            {mode === "gift" ? (
              <Gift className="h-5 w-5 text-fuchsia-600" />
            ) : (
              <ArrowLeftRight className="h-5 w-5 text-primary" />
            )}
            {mode === "gift" ? "Send a Gift to a Friend" : "New Trade Offer"}
          </DialogTitle>
          <DialogDescription className="text-xs">
            Trade spendable XP or owned cosmetics with accepted friends. Traded XP does not change leaderboard rankings.
          </DialogDescription>
        </DialogHeader>

        <div className="grid grid-cols-2 gap-1.5 rounded-xl bg-muted/60 p-1">
          <button
            type="button"
            onClick={() => setMode("trade")}
            className={`flex items-center justify-center gap-1.5 rounded-lg py-2 text-xs font-bold transition-colors ${
              mode === "trade"
                ? "bg-primary text-primary-foreground shadow-sm"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <ArrowLeftRight className="h-3.5 w-3.5" /> Trade (Swap)
          </button>
          <button
            type="button"
            onClick={() => { setMode("gift"); setRequestedXp("0"); setRequestedIds([]); }}
            className={`flex items-center justify-center gap-1.5 rounded-lg py-2 text-xs font-bold transition-colors ${
              mode === "gift"
                ? "bg-gradient-to-r from-fuchsia-600 to-rose-500 text-white shadow-sm"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <Gift className="h-3.5 w-3.5" /> Gift (One-way)
          </button>
        </div>

        {/* Friend Selector */}
        <section className="space-y-2">
          <div className="flex items-center justify-between gap-2">
            <label className="flex items-center gap-1.5 text-xs font-black uppercase tracking-wide text-muted-foreground">
              <Users className="h-3.5 w-3.5" /> Friend
            </label>
            {friends.length > 4 && (
              <Input
                value={friendSearch}
                onChange={(e) => setFriendSearch(e.target.value)}
                placeholder="Search friends…"
                className="h-8 w-44 rounded-lg text-xs"
              />
            )}
          </div>
          {loadingFriends ? (
            <div className="flex items-center gap-2 rounded-xl border p-3 text-xs text-muted-foreground">
              <Loader2 className="h-4 w-4 animate-spin" /> Loading your friends…
            </div>
          ) : friends.length === 0 ? (
            <div className="rounded-xl border border-dashed p-4 text-center text-xs text-muted-foreground">
              No accepted friends yet. Connect with classmates in the <strong>Network · Friends</strong> tab to start trading.
            </div>
          ) : (
            <div className="flex flex-wrap gap-1.5">
              {filteredFriends.map((friend) => {
                const active = friend.id === selectedFriendId;
                return (
                  <button
                    key={friend.id}
                    type="button"
                    onClick={() => setSelectedFriendId(friend.id)}
                    className={`rounded-full border px-3 py-1.5 text-xs font-bold transition-colors ${
                      active
                        ? "border-primary bg-primary text-primary-foreground"
                        : "border-border bg-background text-foreground hover:bg-muted"
                    }`}
                  >
                    {formatFriendName(friend)}
                    {friend.student_class ? (
                      <span className={`ml-1 text-[10px] font-normal ${active ? "text-primary-foreground/80" : "text-muted-foreground"}`}>
                        · {friend.student_class}
                      </span>
                    ) : null}
                  </button>
                );
              })}
            </div>
          )}
        </section>

        {selectedFriend && (
          <div className="space-y-4">
            {/* You Give */}
            <section className="space-y-2.5 rounded-2xl border border-rose-200/70 bg-rose-50/40 p-3 dark:border-rose-900/40 dark:bg-rose-950/15">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h3 className="text-xs font-black uppercase tracking-wide text-rose-700 dark:text-rose-300">
                  You Give
                </h3>
                <span className="text-[11px] font-semibold text-muted-foreground tabular-nums">
                  Balance: <strong className="text-foreground">{currentPoints.toLocaleString("en-IN")} XP</strong> · Items: {offeredIds.length}/{MAX_ITEMS_PER_SIDE}
                </span>
              </div>
              <div className="flex flex-wrap items-center gap-1.5">
                <Input
                  type="number"
                  min={0}
                  max={Math.min(MAX_XP_PER_SIDE, currentPoints)}
                  value={offeredXp}
                  onChange={(e) => setOfferedXp(e.target.value)}
                  aria-label="XP you give"
                  className="h-9 w-28 rounded-xl bg-background text-xs font-bold tabular-nums"
                />
                <span className="text-xs font-bold text-muted-foreground">XP</span>
                {XP_PRESETS.filter((v) => v <= currentPoints).map((value) => (
                  <button
                    key={value}
                    type="button"
                    onClick={() => setOfferedXp(String(value))}
                    className={`rounded-full border px-2.5 py-1 text-[10px] font-bold ${
                      parsedOfferedXp === value
                        ? "border-primary bg-primary text-primary-foreground"
                        : "border-border bg-background text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    {value === 0 ? "None" : value}
                  </button>
                ))}
              </div>
              {parsedOfferedXp > currentPoints && (
                <p className="text-[11px] font-semibold text-destructive">
                  You only have {currentPoints.toLocaleString("en-IN")} XP available.
                </p>
              )}
              {parsedOfferedXp > MAX_XP_PER_SIDE && (
                <p className="text-[11px] font-semibold text-destructive">
                  Maximum {MAX_XP_PER_SIDE.toLocaleString("en-IN")} XP per side.
                </p>
              )}
              {renderItemPicker(
                myItems,
                offeredIds,
                "offered",
                "You don't own any tradable cosmetics yet."
              )}
            </section>

            {/* You Receive */}
            {mode === "trade" && (
              <section className="space-y-2.5 rounded-2xl border border-emerald-200/70 bg-emerald-50/40 p-3 dark:border-emerald-900/40 dark:bg-emerald-950/15">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <h3 className="text-xs font-black uppercase tracking-wide text-emerald-700 dark:text-emerald-300">
                    You Ask For ({formatFriendName(selectedFriend)})
                  </h3>
                  <span className="text-[11px] font-semibold text-muted-foreground tabular-nums">
                    Max {MAX_XP_PER_SIDE.toLocaleString("en-IN")} XP · Items: {requestedIds.length}/{MAX_ITEMS_PER_SIDE}
                  </span>
                </div>
                <div className="flex flex-wrap items-center gap-1.5">
                  <Input
                    type="number"
                    min={0}
                    max={MAX_XP_PER_SIDE}
                    value={requestedXp}
                    onChange={(e) => setRequestedXp(e.target.value)}
                    aria-label="XP you request"
                    className="h-9 w-28 rounded-xl bg-background text-xs font-bold tabular-nums"
                  />
                  <span className="text-xs font-bold text-muted-foreground">XP</span>
                  {XP_PRESETS.map((value) => (
                    <button
                      key={value}
                      type="button"
                      onClick={() => setRequestedXp(String(value))}
                      className={`rounded-full border px-2.5 py-1 text-[10px] font-bold ${
                        parsedRequestedXp === value
                          ? "border-primary bg-primary text-primary-foreground"
                          : "border-border bg-background text-muted-foreground hover:text-foreground"
                      }`}
                    >
                      {value === 0 ? "None" : value}
                    </button>
                  ))}
                </div>
                {renderItemPicker(
                  friendItems,
                  requestedIds,
                  "requested",
                  `${formatFriendName(selectedFriend)} doesn't own any tradable cosmetics yet.`
                )}
              </section>
            )}

            {/* Optional Note */}
            <div className="space-y-1">
              <label className="text-[11px] font-bold text-muted-foreground">
                Note (optional, {message.length}/160)
              </label>
              <Textarea
                value={message}
                maxLength={160}
                rows={2}
                onChange={(e) => setMessage(e.target.value)}
                placeholder={mode === "gift" ? "Write a nice note with your gift…" : "Say what you'd like to swap…"}
                className="rounded-xl text-xs resize-none"
              />
            </div>

            {/* Summary */}
            <div className="rounded-xl border bg-muted/40 p-3 text-xs space-y-1">
              <div className="flex items-center gap-1.5 font-bold text-foreground">
                <Sparkles className="h-3.5 w-3.5 text-amber-500" />
                Summary
              </div>
              <p className="text-muted-foreground">
                You give:{" "}
                <strong className="text-foreground">
                  {parsedOfferedXp > 0 ? `${parsedOfferedXp.toLocaleString("en-IN")} XP` : ""}
                  {parsedOfferedXp > 0 && offeredIds.length > 0 ? " + " : ""}
                  {offeredIds.length > 0 ? `${offeredIds.length} item${offeredIds.length === 1 ? "" : "s"}` : ""}
                  {!hasOffer ? "Nothing" : ""}
                </strong>
              </p>
              {mode === "trade" && (
                <p className="text-muted-foreground">
                  You receive:{" "}
                  <strong className="text-foreground">
                    {parsedRequestedXp > 0 ? `${parsedRequestedXp.toLocaleString("en-IN")} XP` : ""}
                    {parsedRequestedXp > 0 && requestedIds.length > 0 ? " + " : ""}
                    {requestedIds.length > 0 ? `${requestedIds.length} item${requestedIds.length === 1 ? "" : "s"}` : ""}
                    {!hasRequest ? "Nothing (one-way gift)" : ""}
                  </strong>
                </p>
              )}
              <p className="text-[10px] text-muted-foreground">
                Equipped items you trade are automatically unequipped. Offers expire after 72 hours. Trades are final once accepted.
              </p>
            </div>
          </div>
        )}

        {error && (
          <p className="rounded-xl border border-destructive/40 bg-destructive/10 px-3 py-2 text-xs font-semibold text-destructive">
            {error}
          </p>
        )}

        <DialogFooter className="flex-row gap-2 sm:justify-end">
          <Button
            type="button"
            variant="outline"
            disabled={submitting}
            onClick={() => onOpenChange(false)}
            className="flex-1 rounded-xl text-xs font-bold sm:flex-none"
          >
            Cancel
          </Button>
          <Button
            type="button"
            disabled={!canSubmit}
            onClick={() => void handleSubmit()}
            className="flex-1 rounded-xl text-xs font-bold sm:flex-none"
          >
            {submitting && <Loader2 className="mr-1.5 h-3.5 w-3.5 animate-spin" />}
            {mode === "gift" ? "Send Gift" : "Send Trade Offer"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
