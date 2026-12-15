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
        console.error('Error fetching user level:', error);
      } finally { setLoading(false); }
    };
    fetchUserLevel();
  }, [userPoints]);

  if (loading) {
    return (
      <div className="flex h-full min-w-0 animate-pulse flex-col gap-3 rounded-2xl border border-border/70 bg-card p-3.5 shadow-xs sm:p-4">
        <div className="flex items-center justify-between">
          <div className="h-9 w-9 rounded-xl bg-muted/60" />
          <div className="h-5 w-20 rounded-full bg-muted/50" />
        </div>
        <div className="h-7 w-24 rounded bg-muted/50" />
        <div className="mt-auto h-10 rounded-xl bg-muted/40" />
      </div>
    );
  }

  if (!levelInfo) return null;

  const IconComponent = Icons[levelInfo.icon_name as keyof typeof Icons] as React.ComponentType<any>;
  const levelColor = levelInfo.color || "#6366f1";

  return (
    <div className="flex h-full min-w-0 flex-col gap-3 rounded-2xl border border-border/70 bg-card p-3.5 shadow-xs transition-colors duration-200 hover:border-indigo-500/30 sm:p-4">
      {/* Header: level icon tile + tier name */}
      <div className="flex items-center justify-between gap-2">
        <span className="grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-indigo-500/10">
          {IconComponent ? (
            <IconComponent className="h-[18px] w-[18px]" style={{ color: levelColor }} />
          ) : (
            <Award className="h-[18px] w-[18px] text-indigo-600" />
          )}
        </span>

        <span
          className="max-w-[62%] truncate rounded-full bg-indigo-500/10 px-2 py-0.5 text-[11px] font-bold text-indigo-700 dark:text-indigo-300"
          title={levelInfo.name}
        >
          {levelInfo.name}
        </span>
      </div>

      {/* Level number + total XP */}
      <div className="min-w-0">
        <p className="flex items-baseline gap-1.5 leading-none">
          <span className="text-2xl font-black tracking-tight text-foreground tabular-nums sm:text-[28px]">
            Lv.{levelInfo.level_number}
          </span>
          <span className="text-xs font-semibold text-muted-foreground">Tier</span>
        </p>
        <div className="mt-2 flex items-center justify-between gap-1 border-t border-border/50 pt-2 text-[11px] text-muted-foreground">
          <span className="flex min-w-0 items-center gap-1" title={`${(userPoints || 0).toLocaleString()} XP`}>
            <Star className="h-3.5 w-3.5 shrink-0 text-indigo-500" />
            <strong className="font-bold text-foreground tabular-nums">{formatCompactNumber(userPoints || 0)}</strong>
            <span>XP</span>
          </span>
          <span className="shrink-0 font-bold tabular-nums text-indigo-600 dark:text-indigo-400">
            {Math.round(levelInfo.progress_to_next)}%
          </span>
        </div>
      </div>

      {/* Progress to next level */}
      <div className="mt-auto flex min-h-10 flex-col justify-center gap-1.5 rounded-xl bg-muted/60 px-2.5 py-1.5">
        <div className="flex min-w-0 items-center justify-between gap-1.5 text-[11px] font-semibold">
          <span className="flex items-center gap-1 whitespace-nowrap text-muted-foreground">
            <TrendingUp className="h-3.5 w-3.5 shrink-0 text-indigo-500" />
            <span>Lv.{levelInfo.level_number + 1}</span>
          </span>
          {levelInfo.points_to_next > 0 ? (
            <span className="shrink-0 whitespace-nowrap font-bold tabular-nums text-foreground" title={`+${levelInfo.points_to_next.toLocaleString()} XP`}>
              +{formatCompactNumber(levelInfo.points_to_next)} XP
            </span>
          ) : (
            <span className="flex shrink-0 items-center gap-1 whitespace-nowrap font-bold text-emerald-500">
              <Sparkles className="h-3 w-3" /> Max
            </span>
          )}
        </div>
        <Progress value={levelInfo.progress_to_next} className="h-1.5 rounded-full bg-muted" />
      </div>
    </div>
  );
};

export default LevelProgress;
