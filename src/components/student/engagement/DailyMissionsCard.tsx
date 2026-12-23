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
    <Card className="flex h-full flex-col overflow-hidden rounded-2xl border border-border bg-card shadow-xs">
      <CardHeader className="p-4 sm:p-5 pb-3 sm:pb-3">
        <div className="flex items-start justify-between gap-2">
          <div className="min-w-0">
            <CardTitle className="flex flex-wrap items-center gap-2 text-base font-bold tracking-tight text-foreground">
              <span className="grid h-7 w-7 shrink-0 place-items-center rounded-lg bg-slate-900 text-white dark:bg-slate-100 dark:text-slate-900">
                <Target className="h-4 w-4" />
              </span>
              <span>Daily Missions</span>
              <span className="inline-flex items-center gap-1 rounded-md border border-emerald-200 bg-emerald-50 px-1.5 py-0.5 text-[10px] font-semibold text-emerald-700 dark:border-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                <ShieldCheck className="h-3 w-3" /> Verified
              </span>
            </CardTitle>
            <p className="mt-1.5 text-sm text-muted-foreground">
              Complete 3 actions today for the +{status.chest_xp} XP chest.
            </p>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={() => void loadStatus()}
            disabled={busyKey !== null}
            aria-label="Refresh mission verification"
            className="h-8 w-8 rounded-lg shrink-0 text-muted-foreground hover:text-foreground"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${busyKey ? "animate-spin" : ""}`} />
          </Button>
        </div>

        <div className="mt-3 space-y-1.5">
          <div className="flex items-center justify-between text-[11px] font-medium">
            <span className="text-muted-foreground">Progress</span>
            <span className="tabular-nums font-semibold text-foreground">
              {claimedCount} of {status.missions.length} claimed
            </span>
          </div>
          <Progress value={pct} className="h-1.5 bg-muted" />
        </div>
      </CardHeader>

      <CardContent className="flex flex-1 flex-col gap-2 p-4 sm:p-5 pt-0 sm:pt-0 max-sm:gap-1">
        {status.missions.map((mission) => {
          const isBusy = busyKey === mission.key;
          return (
            <div
              key={mission.key}
              className={`flex items-center gap-3 rounded-xl border p-3 transition-colors max-sm:rounded-none max-sm:border-x-0 max-sm:border-t-0 max-sm:bg-transparent max-sm:px-0 ${
                mission.claimed
                  ? "border-emerald-200 bg-emerald-50/70 dark:border-emerald-900 dark:bg-emerald-950/30"
                  : mission.verified
                  ? "border-amber-200 bg-amber-50/70 dark:border-amber-900 dark:bg-amber-950/30"
                  : "border-border bg-muted/30"
              }`}
            >
              <div
                className={`grid h-8 w-8 shrink-0 place-items-center rounded-lg ${
                  mission.claimed
                    ? "bg-emerald-600 text-white"
                    : mission.verified
                    ? "bg-amber-500 text-white"
                    : "bg-background border border-border text-muted-foreground"
                }`}
              >
                {mission.claimed ? (
                  <CheckCircle2 className="h-4 w-4" />
                ) : mission.verified ? (
                  <Sparkles className="h-4 w-4" />
                ) : (
                  <Lock className="h-3.5 w-3.5" />
                )}
              </div>

              <div className="min-w-0 flex-1">
                <p className="text-sm font-semibold text-foreground leading-snug">
                  {mission.title}
                </p>
                <p className="text-xs text-muted-foreground mt-1 leading-relaxed">
                  {mission.claimed
                    ? `Claimed · +${mission.xp} XP`
                    : mission.verified
                    ? "Verified — ready to claim"
                    : mission.hint}
                </p>
              </div>

              <div className="shrink-0">
                {mission.claimed ? (
                  <span className="inline-flex items-center rounded-md bg-emerald-100 px-2 py-1 text-[10px] font-bold text-emerald-800 dark:bg-emerald-900/50 dark:text-emerald-300">
                    Done
                  </span>
                ) : mission.verified ? (
                  <Button
                    type="button"
                    size="sm"
                    disabled={busyKey !== null}
                    onClick={() => void handleClaim(mission.key)}
                    className="h-9 rounded-lg bg-amber-500 hover:bg-amber-600 text-white font-bold text-[11px] px-2.5"
                  >
                    {isBusy ? (
                      <RefreshCw className="h-3 w-3 animate-spin" />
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
                    className="h-9 rounded-lg text-xs font-semibold px-3"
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
          className={`mt-auto flex items-center justify-between gap-2.5 rounded-xl border p-3 ${
            status.chest_claimed
              ? "border-emerald-200 bg-emerald-50/70 dark:border-emerald-900 dark:bg-emerald-950/30"
              : status.chest_ready
              ? "border-primary/40 bg-primary/5"
              : "border-dashed border-border bg-muted/20"
          }`}
        >
          <div className="flex items-center gap-2.5 min-w-0">
            <div
              className={`grid h-8 w-8 shrink-0 place-items-center rounded-lg ${
                status.chest_claimed
                  ? "bg-emerald-600 text-white"
                  : status.chest_ready
                  ? "bg-primary text-primary-foreground"
                  : "bg-muted text-muted-foreground"
              }`}
            >
              <Gift className="h-4 w-4" />
            </div>
            <div className="min-w-0">
              <p className="text-sm font-bold text-foreground">Bonus Chest</p>
              <p className="text-[11px] text-muted-foreground truncate">
                {status.chest_claimed
                  ? "Opened today"
                  : status.chest_ready
                  ? "Ready to open"
                  : "Complete all 3 missions"}
              </p>
            </div>
          </div>

          <Button
            type="button"
            size="sm"
            disabled={!status.chest_ready || status.chest_claimed || busyKey !== null}
            onClick={() => void handleClaim("daily_chest")}
            className="h-8 rounded-lg bg-slate-900 hover:bg-slate-800 text-white dark:bg-slate-100 dark:text-slate-900 dark:hover:bg-slate-200 font-bold text-[11px] px-3 shrink-0 disabled:opacity-40"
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
