import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import {
  CheckCircle2,
  Gift,
  Lock,
  RefreshCw,
  ShieldCheck,
  Sparkles,
  Target,
} from "lucide-react";

interface MissionItem {
  key: "study_or_bookmark" | "quiz_or_arcade" | "review_or_request";
  title: string;
  hint: string;
  xp: number;
  verified: boolean;
  claimed: boolean;
}

interface MissionsStatus {
  mission_date: string;
  missions: MissionItem[];
  chest_xp: number;
  chest_ready: boolean;
  chest_claimed: boolean;
}

interface DailyMissionsCardProps {
  userId?: string;
  onPointsClaimed?: () => void;
  onNavigateTab?: (tab: string) => void;
}

export default function DailyMissionsCard({
  userId,
  onPointsClaimed,
  onNavigateTab,
}: DailyMissionsCardProps) {
  const { toast } = useToast();
  const [status, setStatus] = useState<MissionsStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [busyKey, setBusyKey] = useState<string | null>(null);

  const loadStatus = useCallback(async () => {
    if (!userId) return;
    try {
      const { data, error } = await (supabase as any).rpc("daily_missions_status");
      if (!error && data) {
        setStatus(data as MissionsStatus);
      }
    } catch {
      // Silently fail if migration isn't available in an older tenant
    } finally {
      setLoading(false);
    }
  }, [userId]);

  useEffect(() => {
    void loadStatus();
  }, [loadStatus]);

  const handleClaim = async (key: string) => {
    if (busyKey) return;
    setBusyKey(key);
    try {
      const { data, error } = await (supabase as any).rpc("claim_daily_mission", {
        p_mission_key: key,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: data?.already_claimed ? "Already Claimed" : "Not Verified Yet",
          description:
            data?.error || "Complete the real activity first so our server can verify it.",
          variant: data?.already_claimed ? "default" : "destructive",
        });
        await loadStatus();
        return;
      }

      toast({
        title: key === "daily_chest" ? "Mystery Chest Unlocked!" : "Mission Completed!",
        description: `+${data.xp_awarded} XP verified and added to your account.`,
      });
      await loadStatus();
      onPointsClaimed?.();
    } catch (err: any) {
      toast({
        title: "Could not claim reward",
        description: err?.message || "Please try again in a moment.",
        variant: "destructive",
      });
    } finally {
      setBusyKey(null);
    }
  };

  if (loading || !status) return null;

  const claimedCount = status.missions.filter((m) => m.claimed).length;
  const pct = Math.round((claimedCount / Math.max(1, status.missions.length)) * 100);

  const goToMission = (key: MissionItem["key"]) => {
    if (!onNavigateTab) return;
    if (key === "study_or_bookmark") onNavigateTab("study-resources");
    else if (key === "quiz_or_arcade") onNavigateTab("quizzes");
    else onNavigateTab("catalog");
  };

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <div className="flex items-start justify-between gap-3">
          <div>
            <CardTitle className="flex items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
              <span className="grid h-7 w-7 place-items-center rounded-xl bg-amber-500/15 text-amber-600 dark:text-amber-400">
                <Target className="h-4 w-4" />
              </span>
              <span>Daily Missions</span>
              <Badge
                variant="secondary"
                className="ml-0.5 text-[10px] font-bold bg-emerald-500/10 text-emerald-700 dark:text-emerald-300 border-emerald-500/20"
              >
                <ShieldCheck className="mr-1 h-3 w-3" /> Verified
              </Badge>
            </CardTitle>
            <p className="mt-1 text-[11px] text-muted-foreground">
              Complete 3 real actions today to unlock the +{status.chest_xp} XP Mystery Chest.
            </p>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={() => void loadStatus()}
            disabled={busyKey !== null}
            aria-label="Refresh mission verification"
            className="h-8 w-8 rounded-xl shrink-0"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${busyKey ? "animate-spin" : ""}`} />
          </Button>
        </div>

        <div className="mt-3 space-y-1">
          <div className="flex items-center justify-between text-[11px] font-semibold">
            <span className="text-muted-foreground">Today's progress</span>
            <span className="tabular-nums text-foreground">
              {claimedCount} / {status.missions.length} claimed
            </span>
          </div>
          <Progress value={pct} className="h-2 bg-muted" />
        </div>
      </CardHeader>

      <CardContent className="space-y-2.5 p-4 pt-0 sm:p-5 sm:pt-0">
        {status.missions.map((mission) => {
          const isBusy = busyKey === mission.key;
          return (
            <div
              key={mission.key}
              className={`flex items-center gap-3 rounded-2xl border p-3 transition-colors ${
                mission.claimed
                  ? "border-emerald-500/25 bg-emerald-500/5"
                  : mission.verified
                  ? "border-amber-500/35 bg-amber-500/5"
                  : "border-border/60 bg-muted/20"
              }`}
            >
              <div
                className={`grid h-9 w-9 shrink-0 place-items-center rounded-xl ${
                  mission.claimed
                    ? "bg-emerald-500/15 text-emerald-600 dark:text-emerald-400"
                    : mission.verified
                    ? "bg-amber-500/20 text-amber-600 dark:text-amber-400"
                    : "bg-muted text-muted-foreground"
                }`}
              >
                {mission.claimed ? (
                  <CheckCircle2 className="h-4.5 w-4.5" />
                ) : mission.verified ? (
                  <Sparkles className="h-4.5 w-4.5" />
                ) : (
                  <Lock className="h-4 w-4" />
                )}
              </div>

              <div className="min-w-0 flex-1">
                <p className="text-xs sm:text-sm font-bold text-foreground leading-snug">
                  {mission.title}
                </p>
                <p className="text-[11px] text-muted-foreground truncate mt-0.5">
                  {mission.claimed
                    ? `Completed · +${mission.xp} XP awarded`
                    : mission.verified
                    ? "Activity verified! Ready to claim."
                    : mission.hint}
                </p>
              </div>

              <div className="shrink-0">
                {mission.claimed ? (
                  <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border-emerald-500/30 text-[10px] font-bold">
                    Done
                  </Badge>
                ) : mission.verified ? (
                  <Button
                    type="button"
                    size="sm"
                    disabled={busyKey !== null}
                    onClick={() => void handleClaim(mission.key)}
                    className="h-8 rounded-xl bg-amber-500 hover:bg-amber-600 text-white font-bold text-xs px-3"
                  >
                    {isBusy ? (
                      <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                    ) : (
                      `+${mission.xp} XP`
                    )}
                  </Button>
                ) : (
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    onClick={() => goToMission(mission.key)}
                    className="h-8 rounded-xl text-[11px] font-bold px-2.5"
                  >
                    Go
                  </Button>
                )}
              </div>
            </div>
          );
        })}

        {/* Mystery Chest Bonus Row */}
        <div
          className={`flex items-center justify-between gap-3 rounded-2xl border p-3.5 ${
            status.chest_claimed
              ? "border-emerald-500/30 bg-emerald-500/10"
              : status.chest_ready
              ? "border-violet-500/40 bg-gradient-to-r from-violet-500/10 via-fuchsia-500/10 to-amber-500/10"
              : "border-dashed border-border bg-muted/15"
          }`}
        >
          <div className="flex items-center gap-2.5 min-w-0">
            <div
              className={`grid h-10 w-10 shrink-0 place-items-center rounded-xl ${
                status.chest_claimed
                  ? "bg-emerald-500/20 text-emerald-600 dark:text-emerald-400"
                  : status.chest_ready
                  ? "bg-violet-600 text-white shadow-sm"
                  : "bg-muted text-muted-foreground"
              }`}
            >
              <Gift className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <p className="text-xs sm:text-sm font-black text-foreground">
                Mystery Bonus Chest
              </p>
              <p className="text-[11px] text-muted-foreground truncate">
                {status.chest_claimed
                  ? "Opened today! Come back tomorrow."
                  : status.chest_ready
                  ? "All 3 missions verified! Claim your bonus."
                  : `Claim all 3 missions to unlock +${status.chest_xp} XP`}
              </p>
            </div>
          </div>

          <Button
            type="button"
            size="sm"
            disabled={!status.chest_ready || status.chest_claimed || busyKey !== null}
            onClick={() => void handleClaim("daily_chest")}
            className="h-9 rounded-xl bg-gradient-to-r from-violet-600 to-fuchsia-600 hover:opacity-95 text-white font-bold text-xs px-3.5 shrink-0 disabled:opacity-45"
          >
            {status.chest_claimed
              ? "Opened"
              : busyKey === "daily_chest"
              ? "Opening…"
              : `+${status.chest_xp} XP`}
          </Button>
        </div>
      </CardContent>
    </Card>
  );
}
