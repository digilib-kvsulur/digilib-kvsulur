import { useCallback, useEffect, useState } from "react";
import { Clock3, Gift, Sparkles, Zap } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { getCosmeticLabel } from "@/lib/cosmetics";

interface SpinStatus {
  cost_xp: number;
  available: boolean;
  next_spin_at: string | null;
  available_cosmetics: number;
}

interface SpinReward {
  reward_type: "cosmetic" | "xp_boost";
  item_key: string | null;
  item_name: string;
  rarity: string;
  boost_ends_at: string | null;
}

const RARITY_STYLE: Record<string, string> = {
  common: "border-slate-300 bg-slate-100 text-slate-800 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-100",
  rare: "border-sky-300 bg-sky-50 text-sky-800 dark:border-sky-800 dark:bg-sky-950/60 dark:text-sky-200",
  epic: "border-violet-300 bg-violet-50 text-violet-800 dark:border-violet-800 dark:bg-violet-950/60 dark:text-violet-200",
  legendary: "border-amber-300 bg-gradient-to-r from-amber-100 to-yellow-50 text-amber-900 dark:border-amber-700 dark:from-amber-950/60 dark:to-yellow-950/40 dark:text-amber-200",
  bonus: "border-fuchsia-300 bg-fuchsia-50 text-fuchsia-800 dark:border-fuchsia-800 dark:bg-fuchsia-950/60 dark:text-fuchsia-200",
};

const formatWait = (ms: number) => {
  const sec = Math.max(0, Math.ceil(ms / 1000));
  const hours = Math.floor(sec / 3600);
  const minutes = Math.floor((sec % 3600) / 60);
  const seconds = sec % 60;
  return `${String(hours).padStart(2, "0")}:${String(minutes).padStart(2, "0")}:${String(seconds).padStart(2, "0")}`;
};

export default function MysteryGiftSpin({
  points,
  onReward,
}: {
  points: number;
  onReward: () => Promise<void> | void;
}) {
  const [status, setStatus] = useState<SpinStatus | null>(null);
  const [now, setNow] = useState(Date.now());
  const [opening, setOpening] = useState(false);
  const [reward, setReward] = useState<SpinReward | null>(null);
  const [errorMessage, setErrorMessage] = useState("");

  const loadStatus = useCallback(async () => {
    const { data, error } = await (supabase as any).rpc("xp_cosmetic_spin_status");
    if (!error && data) setStatus(data as SpinStatus);
  }, []);

  useEffect(() => {
    void loadStatus();
    const refreshId = window.setInterval(() => void loadStatus(), 30000);
    const tickId = window.setInterval(() => setNow(Date.now()), 1000);
    return () => {
      window.clearInterval(refreshId);
      window.clearInterval(tickId);
    };
  }, [loadStatus]);

  const nextAt = status?.next_spin_at ? new Date(status.next_spin_at).getTime() : 0;
  const waitMs = Math.max(0, nextAt - now);
  const isCooling = waitMs > 0;
  const canAfford = points >= (status?.cost_xp || 200);

  const openGift = async () => {
    if (opening || isCooling || !canAfford) return;
    setOpening(true);
    setReward(null);
    setErrorMessage("");
    try {
      const { data, error } = await (supabase as any).rpc("spin_xp_cosmetic_gift");
      if (error) throw error;
      if (!data?.ok) {
        setErrorMessage(data?.error || "The gift could not be opened. Try again.");
        if (data?.next_spin_at) setStatus((current) => current ? { ...current, available: false, next_spin_at: data.next_spin_at } : current);
        setOpening(false);
        return;
      }
      setStatus((current) => current ? { ...current, available: false, next_spin_at: data.next_spin_at } : current);
      if (data.reward_type === "xp_boost") window.dispatchEvent(new Event("xp-boost-changed"));
      await new Promise((resolve) => window.setTimeout(resolve, 1250));
      setReward(data as SpinReward);
      await onReward();
    } catch (error: any) {
      setErrorMessage(error?.message || "The gift could not be opened. Try again.");
    } finally {
      setOpening(false);
      void loadStatus();
    }
  };

  return (
    <section className="mx-auto max-w-2xl overflow-hidden rounded-3xl border border-violet-300/50 bg-gradient-to-br from-violet-500/10 via-card to-amber-400/10 shadow-sm">
      <div className="grid gap-5 p-5 sm:grid-cols-[minmax(0,1fr)_210px] sm:items-center sm:p-7">
        <div className="space-y-3">
          <div>
            <div className="mb-1 flex items-center gap-2 text-xs font-black uppercase tracking-[0.16em] text-violet-700 dark:text-violet-300">
              <Sparkles className="h-4 w-4" /> Mystery gift
            </div>
            <h3 className="text-xl font-black tracking-tight text-foreground">A little surprise for your collection</h3>
            <p className="mt-1.5 max-w-lg text-sm leading-relaxed text-muted-foreground">
              Open one gift every five hours. It may contain an unowned cosmetic or a short 2× XP boost. Your reward is chosen on the server.
            </p>
          </div>
          <div className="flex flex-wrap gap-2">
            <Badge variant="outline" className="border-amber-400/40 bg-amber-500/10 font-bold text-amber-800 dark:text-amber-200">200 XP per gift</Badge>
            <Badge variant="outline" className="border-border/70 bg-background/70 font-semibold">{status?.available_cosmetics ?? "…"} cosmetics left to collect</Badge>
          </div>
          <p className="text-[11px] text-muted-foreground">Rarity chances: Common 52% · Rare 28% · Epic 13% · Legendary 4% · 2× XP boost 3%.</p>
        </div>

        <div className="flex flex-col items-center justify-center gap-3 rounded-2xl border border-white/50 bg-background/65 p-4 text-center shadow-inner dark:border-white/10">
          <div className={`relative grid h-24 w-24 place-items-center rounded-3xl border border-violet-300/50 bg-gradient-to-br from-violet-500/20 to-amber-400/20 shadow-md transition-transform ${opening ? "scale-110 animate-bounce" : ""}`}>
            {opening ? <Sparkles className="absolute -right-2 -top-2 h-6 w-6 animate-pulse text-amber-500" /> : null}
            <Gift className={`h-12 w-12 text-violet-700 transition-transform dark:text-violet-300 ${opening ? "rotate-6 scale-110" : ""}`} />
          </div>
          <Button type="button" onClick={() => void openGift()} disabled={opening || isCooling || !canAfford} className="w-full rounded-xl font-black">
            {opening ? "Opening your gift…" : isCooling ? `Ready in ${formatWait(waitMs)}` : !canAfford ? "Need 200 XP" : "Open mystery gift"}
          </Button>
          {isCooling && !opening && <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground"><Clock3 className="h-3 w-3" /> One gift every five hours</p>}
        </div>
      </div>

      {errorMessage && <p role="alert" className="mx-5 mb-5 rounded-xl border border-destructive/25 bg-destructive/5 px-3 py-2 text-xs font-medium text-destructive sm:mx-7">{errorMessage}</p>}
      {reward && (
        <div className="mx-5 mb-5 animate-in fade-in slide-in-from-bottom-2 rounded-2xl border border-emerald-400/30 bg-emerald-500/10 p-4 sm:mx-7 sm:mb-7 sm:p-5" aria-live="polite">
          <p className="text-[10px] font-black uppercase tracking-[0.16em] text-emerald-700 dark:text-emerald-300">Gift opened</p>
          <div className="mt-1 flex flex-wrap items-center gap-2">
            <h4 className="text-lg font-black text-foreground">{reward.reward_type === "cosmetic" ? getCosmeticLabel(reward.item_key) || reward.item_name : reward.item_name}</h4>
            <Badge variant="outline" className={`font-black uppercase ${RARITY_STYLE[reward.rarity] || RARITY_STYLE.bonus}`}>
              {reward.rarity}
            </Badge>
          </div>
          <p className="mt-1 text-xs text-muted-foreground">
            {reward.reward_type === "cosmetic"
              ? "Added to your inventory. Equip it from My Inventory in the XP Shop."
              : `Your 2× XP boost is active${reward.boost_ends_at ? ` until ${new Date(reward.boost_ends_at).toLocaleTimeString()}` : ""}.`}
          </p>
          {reward.reward_type === "xp_boost" && <Zap className="mt-2 h-4 w-4 fill-amber-400 text-amber-500" />}
        </div>
      )}
    </section>
  );
}
