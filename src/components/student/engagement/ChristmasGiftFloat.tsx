import { useCallback, useEffect, useState } from "react";
import { Gift, Sparkles, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";

type GiftStatus = {
  opened: boolean;
  claimable: boolean;
  claimed: boolean;
  xp_awarded?: number;
  cosmetic_name?: string;
};

const OPEN_AT = new Date("2026-12-27T19:00:00+05:30").getTime();
const CLOSE_AT = new Date("2026-12-28T00:00:00+05:30").getTime();

function countdown(ms: number) {
  const totalSeconds = Math.max(0, Math.floor(ms / 1000));
  const hours = Math.floor(totalSeconds / 3600);
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  const seconds = totalSeconds % 60;
  return [hours, minutes, seconds].map((v) => String(v).padStart(2, "0")).join(":");
}

export default function ChristmasGiftFloat({ userId, onClaimed }: { userId: string; onClaimed?: () => void }) {
  const { toast } = useToast();
  const [status, setStatus] = useState<GiftStatus | null>(null);
  const [now, setNow] = useState(Date.now());
  const [claiming, setClaiming] = useState(false);
  const [dismissed, setDismissed] = useState(false);

  const loadStatus = useCallback(async () => {
    const { data, error } = await (supabase as any).rpc("christmas_gift_status");
    if (!error && data) setStatus(data as GiftStatus);
  }, [userId]);

  useEffect(() => {
    void loadStatus();
    const timer = window.setInterval(() => {
      setNow(Date.now());
      void loadStatus();
    }, 15000);
    return () => window.clearInterval(timer);
  }, [loadStatus]);

  const claim = async () => {
    if (claiming) return;
    setClaiming(true);
    const { data, error } = await (supabase as any).rpc("claim_christmas_gift");
    setClaiming(false);
    if (error) {
      toast({ title: "Couldn’t claim the gift", description: error.message, variant: "destructive" });
      void loadStatus();
      return;
    }
    setStatus({ opened: true, claimable: false, claimed: true, xp_awarded: data?.xp_awarded, cosmetic_name: data?.cosmetic_name });
    toast({ title: "Your Christmas gift is yours!", description: `+${data?.xp_awarded ?? 500} XP and ${data?.cosmetic_name ?? "a festive surprise"}.` });
    onClaimed?.();
  };

  if (dismissed || now >= CLOSE_AT || !status) return null;
  const opened = status.opened || now >= OPEN_AT;

  return (
    <aside className="fixed bottom-20 right-3 z-[60] w-[min(19rem,calc(100vw-1.5rem))] sm:bottom-5 sm:right-5" aria-label="Christmas gift">
      <div className="relative overflow-hidden rounded-2xl border border-red-200 bg-gradient-to-br from-red-50 via-white to-emerald-50 p-4 shadow-2xl dark:border-red-900 dark:from-red-950 dark:via-card dark:to-emerald-950">
        <Button type="button" variant="ghost" size="icon" className="absolute right-1 top-1 h-7 w-7" aria-label="Dismiss Christmas gift" onClick={() => setDismissed(true)}>
          <X className="h-4 w-4" />
        </Button>
        <div className="flex items-start gap-3 pr-5">
          <div className="santa-gift-drop shrink-0 text-4xl" aria-hidden="true">🎅</div>
          <div className="min-w-0">
            <p className="text-sm font-black text-red-700 dark:text-red-300">A Christmas gift for you!</p>
            <p className="mt-1 text-xs text-muted-foreground">
              {status.claimed
                ? `Claimed: +${status.xp_awarded} XP and ${status.cosmetic_name}.`
                : opened
                  ? "Santa’s gift is open! Claim it before midnight (IST)."
                  : `Santa is on the way · opens in ${countdown(OPEN_AT - now)}`}
            </p>
          </div>
        </div>
        <div className={`my-3 flex justify-center text-5xl ${opened ? "animate-in zoom-in duration-500" : "gift-box-bob"}`} aria-hidden="true">
          {opened ? "🎁✨" : "🎁"}
        </div>
        {status.claimed ? (
          <div className="flex items-center justify-center gap-1 rounded-lg bg-emerald-100 px-3 py-2 text-sm font-bold text-emerald-800 dark:bg-emerald-900/50 dark:text-emerald-200"><Sparkles className="h-4 w-4" />Gift claimed</div>
        ) : opened ? (
          <Button className="w-full bg-red-600 font-bold hover:bg-red-700" disabled={!status.claimable || claiming} onClick={claim}>
            <Gift className="mr-2 h-4 w-4" />{claiming ? "Claiming…" : status.claimable ? "Claim 500 XP + surprise" : "Gift window closed"}
          </Button>
        ) : (
          <div className="rounded-lg bg-white/70 px-3 py-2 text-center text-xs font-semibold text-emerald-800 dark:bg-black/20 dark:text-emerald-200">Opens at 7:00 PM · claim by 12:00 AM IST</div>
        )}
      </div>
    </aside>
  );
}
