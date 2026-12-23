import { useState, useEffect } from "react";
import { Progress } from "@/components/ui/progress";
import { getUserLevel } from "@/lib/userLevelCache";
import { formatCompactNumber } from "@/lib/utils";
import { Award, TrendingUp, Sparkles, Star } from "lucide-react";
import * as Icons from "lucide-react";

interface LevelProgressProps {
  userPoints: number;
}

interface LevelInfo {
  level_number: number;
  name: string;
  min_points: number;
  max_points: number | null;
  icon_name: string;
  color: string;
  description: string;
  progress_to_next: number;
  points_to_next: number;
}

const LevelProgress = ({ userPoints }: LevelProgressProps) => {
  const [levelInfo, setLevelInfo] = useState<LevelInfo | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchUserLevel = async () => {
      try {
        const data = await getUserLevel(userPoints);
        if (data) setLevelInfo(data);
      } catch (error) {
        console.error("Error fetching user level:", error);
      } finally {
        setLoading(false);
      }
    };
    fetchUserLevel();
  }, [userPoints]);

  if (loading) {
    return (
      <div className="flex w-full animate-pulse items-center gap-3 rounded-2xl border border-border/70 bg-card px-3.5 py-2.5 shadow-xs">
        <div className="h-9 w-9 shrink-0 rounded-xl bg-muted/60" />
        <div className="flex-1 space-y-1.5">
          <div className="h-4 w-32 rounded bg-muted/50" />
          <div className="h-2 w-full rounded bg-muted/40" />
        </div>
      </div>
    );
  }

  if (!levelInfo) return null;

  const IconComponent = Icons[levelInfo.icon_name as keyof typeof Icons] as React.ComponentType<any>;
  const levelColor = levelInfo.color || "#6366f1";

  return (
    <div className="w-full min-w-0 rounded-2xl border border-border/70 bg-card px-3.5 py-2.5 shadow-xs transition-colors duration-200 hover:border-indigo-500/30 sm:px-4 sm:py-3">
      <div className="flex items-center gap-3">
        <span className="grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-indigo-500/10">
          {IconComponent ? (
            <IconComponent className="h-[18px] w-[18px]" style={{ color: levelColor }} />
          ) : (
            <Award className="h-[18px] w-[18px] text-indigo-600" />
          )}
        </span>

        <div className="min-w-0 flex-1 space-y-1.5">
          <div className="flex flex-wrap items-center justify-between gap-x-2 gap-y-0.5">
            <div className="flex flex-wrap items-center gap-1.5 min-w-0">
              <span className="text-base font-black tracking-tight text-foreground tabular-nums leading-none">
                Lv.{levelInfo.level_number}
              </span>
              <span className="rounded-full bg-indigo-500/10 px-2 py-0.5 text-[10px] font-bold text-indigo-700 dark:text-indigo-300 whitespace-nowrap">
                {levelInfo.name}
              </span>
            </div>
            <span className="inline-flex items-center gap-1 text-[11px] font-bold text-foreground tabular-nums whitespace-nowrap">
              <Star className="h-3 w-3 shrink-0 text-indigo-500" />
              {formatCompactNumber(userPoints || 0)} XP
              <span className="text-indigo-600 dark:text-indigo-400">
                · {Math.round(levelInfo.progress_to_next)}%
              </span>
            </span>
          </div>

          <div className="flex items-center gap-2">
            <Progress value={levelInfo.progress_to_next} className="h-1.5 flex-1 rounded-full bg-muted" />
            <span className="shrink-0 text-[10px] font-bold whitespace-nowrap tabular-nums">
              {levelInfo.points_to_next > 0 ? (
                <span className="inline-flex items-center gap-0.5 text-muted-foreground">
                  <TrendingUp className="h-3 w-3 text-indigo-500" />
                  +{formatCompactNumber(levelInfo.points_to_next)} to Lv.{levelInfo.level_number + 1}
                </span>
              ) : (
                <span className="inline-flex items-center gap-0.5 text-emerald-500">
                  <Sparkles className="h-3 w-3" /> Max
                </span>
              )}
            </span>
          </div>
        </div>
      </div>
    </div>
  );
};

export default LevelProgress;
