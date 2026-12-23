import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { Crown, RefreshCw, Shield } from "lucide-react";

interface HouseStanding {
  rank: number;
  section: string;
  house: string;
  color: "white" | "red" | "blue" | "green" | "yellow";
  color_label: string;
  student_count: number;
  total_xp: number;
  avg_xp: number;
  gap_to_leader: number;
}

interface HouseWarsPayload {
  scope: string;
  caller_eligible: boolean;
  caller_house: string | null;
  leader_xp: number;
  standings: HouseStanding[];
}

const HOUSE_STYLES: Record<
  HouseStanding["color"],
  { swatch: string; bar: string; badge: string; rowRing: string }
> = {
  white: {
    swatch: "bg-white border-2 border-slate-300 dark:border-slate-500",
    bar: "bg-slate-400 dark:bg-slate-300",
    badge: "bg-slate-100 text-slate-800 border-slate-300 dark:bg-slate-800 dark:text-slate-100",
    rowRing: "ring-1 ring-slate-400/50",
  },
  red: {
    swatch: "bg-red-500 border border-red-600",
    bar: "bg-red-500",
    badge: "bg-red-500/15 text-red-700 border-red-500/30 dark:text-red-300",
    rowRing: "ring-1 ring-red-500/40",
  },
  blue: {
    swatch: "bg-blue-500 border border-blue-600",
    bar: "bg-blue-500",
    badge: "bg-blue-500/15 text-blue-700 border-blue-500/30 dark:text-blue-300",
    rowRing: "ring-1 ring-blue-500/40",
  },
  green: {
    swatch: "bg-emerald-500 border border-emerald-600",
    bar: "bg-emerald-500",
    badge: "bg-emerald-500/15 text-emerald-700 border-emerald-500/30 dark:text-emerald-300",
    rowRing: "ring-1 ring-emerald-500/40",
  },
  yellow: {
    swatch: "bg-amber-400 border border-amber-500",
    bar: "bg-amber-400",
    badge: "bg-amber-400/20 text-amber-800 border-amber-500/40 dark:text-amber-300",
    rowRing: "ring-1 ring-amber-400/50",
  },
};

export default function HouseWarsCard({ userId }: { userId?: string }) {
  const [data, setData] = useState<HouseWarsPayload | null>(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);

  const load = useCallback(async (isRefresh = false) => {
    if (!userId) return;
    if (isRefresh) setRefreshing(true);
    try {
      const { data: res, error } = await (supabase as any).rpc("house_wars_standings");
      if (!error && res) setData(res as HouseWarsPayload);
    } catch {
      // Ignore if migration not yet present
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  if (loading || !data || !data.standings?.length) return null;

  const leader = data.standings[0];
  const callerRow = data.caller_house
    ? data.standings.find((s) => s.house === data.caller_house)
    : null;
  const maxXp = Math.max(1, data.leader_xp || 0);

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <div className="flex items-start justify-between gap-2">
          <div>
            <CardTitle className="flex flex-wrap items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
              <span className="grid h-7 w-7 place-items-center rounded-xl bg-indigo-500/15 text-indigo-600 dark:text-indigo-400">
                <Shield className="h-4 w-4" />
              </span>
              <span>House Wars</span>
              <Badge variant="outline" className="text-[10px] font-bold">
                {data.scope || "Classes 6–10"}
              </Badge>
            </CardTitle>
            <p className="mt-1 text-[11px] text-muted-foreground">
              Sec A Layam (White) · B Ragam (Red) · C Thalam (Blue) · D Bhavam (Green) · E Swaram (Yellow)
            </p>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={() => void load(true)}
            disabled={refreshing}
            aria-label="Refresh House Wars"
            className="h-8 w-8 rounded-xl shrink-0"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${refreshing ? "animate-spin" : ""}`} />
          </Button>
        </div>

        {callerRow && (
          <div className="mt-2.5 rounded-xl bg-muted/40 border border-border/60 px-3 py-2 text-[11px] font-medium text-foreground">
            {callerRow.rank === 1 ? (
              <span>
                👑 Your house <strong>{callerRow.house}</strong> is leading! Keep your streak alive to stay #1.
              </span>
            ) : (
              <span>
                Your house <strong>{callerRow.house}</strong> is <strong>#{callerRow.rank}</strong> — only{" "}
                <strong className="tabular-nums">{callerRow.gap_to_leader.toLocaleString()} XP</strong> behind{" "}
                <strong>{leader.house}</strong>!
              </span>
            )}
          </div>
        )}
      </CardHeader>

      <CardContent className="space-y-2.5 p-4 pt-0 sm:p-5 sm:pt-0">
        {data.standings.map((item) => {
          const style = HOUSE_STYLES[item.color] || HOUSE_STYLES.blue;
          const isMine = data.caller_house === item.house;
          const barWidth = Math.max(item.total_xp > 0 ? 6 : 2, Math.round((item.total_xp / maxXp) * 100));
          return (
            <div
              key={item.section}
              className={`rounded-2xl border border-border/60 bg-muted/20 p-3 transition-colors ${
                isMine ? style.rowRing + " bg-muted/40" : ""
              }`}
            >
              <div className="flex items-center justify-between gap-2 mb-1.5">
                <div className="flex items-center gap-2 min-w-0">
                  <span className={`h-3.5 w-3.5 rounded-full shrink-0 ${style.swatch}`} />
                  <span className="text-xs font-black text-foreground flex items-center gap-1 truncate">
                    {item.rank === 1 && <Crown className="h-3.5 w-3.5 text-amber-500 shrink-0" />}
                    <span>{item.house}</span>
                    <span className="text-[10px] font-semibold text-muted-foreground">
                      (Sec {item.section})
                    </span>
                  </span>
                  {isMine && (
                    <Badge variant="outline" className={`text-[9px] px-1.5 py-0 font-bold ${style.badge}`}>
                      You
                    </Badge>
                  )}
                </div>

                <div className="text-right shrink-0">
                  <p className="text-xs font-black tabular-nums text-foreground">
                    {Number(item.total_xp).toLocaleString()} XP
                  </p>
                  <p className="text-[10px] text-muted-foreground tabular-nums">
                    {item.student_count} students
                  </p>
                </div>
              </div>

              <div className="h-2 w-full overflow-hidden rounded-full bg-background/80 border border-border/40">
                <div
                  className={`h-full rounded-full transition-all duration-500 ${style.bar}`}
                  style={{ width: `${barWidth}%` }}
                />
              </div>
            </div>
          );
        })}
      </CardContent>
    </Card>
  );
}
