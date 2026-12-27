import { useState, useEffect } from "react";
import { Button } from "@/components/ui/button";
import { Flame, Sparkles, Zap, Check } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { getCosmeticLabel } from "@/lib/cosmetics";
import { getXpShopIconSrc } from "@/lib/cosmeticIcons";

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
  const [streakIconSrc, setStreakIconSrc] = useState<string | null>(null);

  useEffect(() => {
    const init = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;
      setUserId(user.id);

      const { data: cosmetics } = await (supabase as any).rpc("get_profiles_cosmetics", { p_user_ids: [user.id] });
      const streakIconKey = Array.isArray(cosmetics) ? cosmetics[0]?.active_cosmetics?.streak_icon : null;
      setStreakIconSrc(streakIconKey ? getXpShopIconSrc(getCosmeticLabel(streakIconKey), "streak_icon") : null);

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
      const { data: boostUntil } = await (supabase as any).rpc("active_xp_boost_until");
      const doubleXpApplied = Boolean(boostUntil && new Date(boostUntil).getTime() > Date.now());
      const { data: earned, error: claimError } = await supabase.rpc("claim_streak_points");
      if (claimError) throw claimError;

      setClaimedToday(true);
      toast({
        title: `Day ${currentStreak} Streak Bonus Claimed!`,
        description: `+${earned || effectivePoints} XP earned${multiplier > 1 ? ` (${multiplierLabel} streak)` : ""}${doubleXpApplied ? " · 2× applied" : ""}`,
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
    <div className="w-full min-w-0 rounded-2xl border border-border/70 bg-card px-3.5 py-2.5 shadow-xs transition-colors duration-200 hover:border-amber-500/30 sm:px-4 sm:py-3">
      <div className="flex items-center justify-between gap-2.5">
        {/* Left: flame icon + streak details */}
        <div className="flex min-w-0 flex-1 items-center gap-2.5">
          <span className="relative grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-amber-500/10 text-amber-500">
            <Flame className="absolute h-[18px] w-[18px] fill-amber-500" />
            {streakIconSrc && <img src={streakIconSrc} alt="" aria-hidden="true" loading="lazy" className="relative h-full w-full rounded-xl object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
          </span>

          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-x-1.5 gap-y-0.5 leading-none">
              <span className="text-base font-black tracking-tight text-foreground tabular-nums">
                {currentStreak}
              </span>
              <span className="text-xs font-semibold text-muted-foreground whitespace-nowrap">
                {currentStreak === 1 ? "day streak" : "days streak"}
              </span>
              {multiplier > 1 && (
                <span className="inline-flex items-center gap-0.5 rounded-full bg-amber-500/10 px-1.5 py-0.5 text-[10px] font-bold text-amber-700 dark:text-amber-400 whitespace-nowrap">
                  <Zap className="h-2.5 w-2.5 fill-current" />
                  {multiplierLabel}
                </span>
              )}
            </div>
            <p className="mt-1 text-[11px] text-muted-foreground whitespace-nowrap">
              Best <strong className="font-bold text-foreground tabular-nums">{longestStreak}d</strong>
              <span className="mx-1.5 opacity-50">·</span>
              Total <strong className="font-bold text-foreground tabular-nums">{totalLoginDays}d</strong>
            </p>
          </div>
        </div>

        {/* Right: compact claim button */}
        <div className="shrink-0">
          {currentStreak > 0 ? (
            <Button
              size="sm"
              onClick={handleClaim}
              disabled={claimedToday || claiming}
              className={`h-8 rounded-lg px-3 text-xs font-bold whitespace-nowrap transition-colors ${
                claimedToday
                  ? "cursor-default bg-muted text-muted-foreground hover:bg-muted"
                  : "bg-amber-500 text-white hover:bg-amber-600 active:scale-[0.98]"
              }`}
            >
              {claimedToday ? (
                <>
                  <Check className="mr-1 h-3.5 w-3.5 shrink-0 text-emerald-500" />
                  Claimed
                </>
              ) : claiming ? (
                "Claiming…"
              ) : (
                <>
                  <Sparkles className="mr-1 h-3.5 w-3.5 shrink-0 text-amber-100" />
                  +{effectivePoints} XP
                </>
              )}
            </Button>
          ) : (
            <span className="inline-flex items-center rounded-xl bg-muted/60 px-2.5 py-1.5 text-[10px] font-semibold text-muted-foreground whitespace-nowrap">
              Starts tomorrow
            </span>
          )}
        </div>
      </div>
    </div>
  );
};

export default LoginStreakCard;
