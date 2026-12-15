import { useState, useEffect } from "react";
import { Button } from "@/components/ui/button";
import { Flame, Sparkles, Zap, Check } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";

interface LoginStreakCardProps {
  currentStreak: number;
  longestStreak: number;
  totalLoginDays: number;
  onPointsClaimed?: () => void;
}

function getStreakMultiplier(streak: number): { multiplier: number; label: string } {
  if (streak >= 28) return { multiplier: 2.0,  label: "2×" };
  if (streak >= 14) return { multiplier: 1.8,  label: "1.8×" };
  if (streak >= 7)  return { multiplier: 1.5,  label: "1.5×" };
  if (streak >= 3)  return { multiplier: 1.2,  label: "1.2×" };
  return { multiplier: 1.0, label: "1×" };
}

const LoginStreakCard = ({ currentStreak, longestStreak, totalLoginDays, onPointsClaimed }: LoginStreakCardProps) => {
  const { toast } = useToast();
  const [userId, setUserId] = useState<string | null>(null);
  const [claimedToday, setClaimedToday] = useState(false);
  const [claiming, setClaiming] = useState(false);
  const [pointsPerStreak, setPointsPerStreak] = useState(10);

  useEffect(() => {
    const init = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;
      setUserId(user.id);

      const { data: profile } = await supabase
        .from("profiles")
        .select("streak_last_claimed")
        .eq("id", user.id)
        .single();

      if (profile) {
        const todayStr = new Date().toISOString().split("T")[0];
        setClaimedToday(profile.streak_last_claimed === todayStr);
      }

      const { data: setting } = await supabase
        .from("system_settings")
        .select("value")
        .eq("key", "points_per_daily_streak")
        .maybeSingle();
      if (setting) {
        setPointsPerStreak(Number(setting.value) || 10);
      }
    };
    init();
  }, []);

  const { multiplier, label: multiplierLabel } = getStreakMultiplier(currentStreak);
  const effectivePoints = Math.round(pointsPerStreak * multiplier);

  const handleClaim = async () => {
    if (!userId || claimedToday || claiming || currentStreak === 0) return;
    setClaiming(true);
    try {
      const { data: earned, error: claimError } = await supabase.rpc("claim_streak_points");
      if (claimError) throw claimError;

      setClaimedToday(true);
      toast({
        title: `🔥 Day ${currentStreak} Streak Bonus Claimed!`,
        description: `+${earned || effectivePoints} XP earned${multiplier > 1 ? ` (${multiplierLabel} multiplier)` : ""}`,
      });
      onPointsClaimed?.();
    } catch (e: any) {
      console.error(e);
      toast({
        title: "Error claiming bonus",
        description: e.message || "Please try again later.",
        variant: "destructive"
      });
    } finally {
      setClaiming(false);
    }
  };

  return (
    <div className="flex h-full min-w-0 flex-col gap-3 rounded-2xl border border-border/70 bg-card p-3.5 shadow-xs transition-colors duration-200 hover:border-amber-500/30 sm:p-4">
      {/* Header: flame tile + multiplier pill */}
      <div className="flex items-center justify-between gap-2">
        <span className="grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-amber-500/10 text-amber-500">
          <Flame className="h-[18px] w-[18px] fill-amber-500" />
        </span>

        {multiplier > 1 ? (
          <span className="inline-flex shrink-0 items-center gap-1 rounded-full bg-amber-500/10 px-2 py-0.5 text-[11px] font-bold text-amber-700 dark:text-amber-400">
            <Zap className="h-3 w-3 fill-current" />
            <span>{multiplierLabel} Boost</span>
          </span>
        ) : (
          <span className="shrink-0 rounded-full bg-muted px-2 py-0.5 text-[11px] font-semibold text-muted-foreground">
            Active
          </span>
        )}
      </div>

      {/* Streak number + best/total */}
      <div className="min-w-0">
        <p className="flex items-baseline gap-1.5 leading-none">
          <span className="text-2xl font-black tracking-tight text-foreground tabular-nums sm:text-[28px]">
            {currentStreak}
          </span>
          <span className="text-xs font-semibold text-muted-foreground">
            {currentStreak === 1 ? "day streak" : "days streak"}
          </span>
        </p>
        <div className="mt-2 flex items-center justify-between gap-1 border-t border-border/50 pt-2 text-[11px] text-muted-foreground">
          <span>
            Best <strong className="font-bold text-foreground tabular-nums">{longestStreak}d</strong>
          </span>
          <span>
            Total <strong className="font-bold text-foreground tabular-nums">{totalLoginDays}d</strong>
          </span>
        </div>
      </div>

      {/* Action / Claim */}
      <div className="mt-auto">
        {currentStreak > 0 ? (
          <Button
            onClick={handleClaim}
            disabled={claimedToday || claiming}
            className={`h-10 w-full rounded-xl text-xs font-bold transition-all sm:text-[13px] ${
              claimedToday
                ? "cursor-default bg-muted text-muted-foreground hover:bg-muted"
                : "bg-gradient-to-r from-amber-500 to-orange-500 text-white shadow-sm shadow-amber-500/20 hover:from-amber-600 hover:to-orange-600 active:scale-[0.98]"
            }`}
          >
            {claimedToday ? (
              <>
                <Check className="mr-1 h-4 w-4 shrink-0 text-emerald-500" />
                <span>Claimed today</span>
              </>
            ) : claiming ? (
              <span>Claiming XP…</span>
            ) : (
              <>
                <Sparkles className="mr-1.5 h-4 w-4 shrink-0 animate-pulse text-amber-200" />
                <span>Claim +{effectivePoints} XP</span>
              </>
            )}
          </Button>
        ) : (
          <div className="flex h-10 items-center justify-center gap-1 rounded-xl bg-muted/60 px-2 text-center text-[11px] font-medium text-muted-foreground">
            Log in tomorrow to start your streak 🔥
          </div>
        )}
      </div>
    </div>
  );
};

export default LoginStreakCard;
